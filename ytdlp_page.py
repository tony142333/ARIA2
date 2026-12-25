"""yt-dlp download page. In server.py:
    from ytdlp_page import router as ytdlp_router
    app.include_router(ytdlp_router)
"""
import ipaddress, os, secrets, socket, subprocess, sys, threading, uuid
from urllib.parse import urlparse

from fastapi import APIRouter, Depends, HTTPException
from fastapi.responses import FileResponse, HTMLResponse
from fastapi.security import HTTPBasic, HTTPBasicCredentials
from pydantic import BaseModel

DOWNLOADS = "/home/ubuntu/downloads"
PASSWORD = os.environ.get("YTDLP_PASSWORD", "")
FORMATS = {
    "best": ["-f", "bv*+ba/b"],
    "1080p": ["-f", "bv*[height<=1080]+ba/b[height<=1080]"],
    "720p": ["-f", "bv*[height<=720]+ba/b[height<=720]"],
    "audio": ["-x", "--audio-format", "mp3"],
}
jobs = {}
security = HTTPBasic()


def auth(c: HTTPBasicCredentials = Depends(security)):
    if not PASSWORD or not secrets.compare_digest(c.password.encode(), PASSWORD.encode()):
        raise HTTPException(401, "Wrong password", {"WWW-Authenticate": "Basic"})


router = APIRouter(prefix="/ytdlp", dependencies=[Depends(auth)])


class Job(BaseModel):
    url: str
    quality: str = "best"


def check_url(url):
    """Reject non-web links and private or metadata addresses."""
    p = urlparse(url)
    if p.scheme not in ("http", "https") or not p.hostname:
        raise HTTPException(400, "Enter an http or https link")
    try:
        infos = socket.getaddrinfo(p.hostname, None)
    except OSError:
        raise HTTPException(400, "Host not found")
    if not all(ipaddress.ip_address(i[4][0]).is_global for i in infos):
        raise HTTPException(400, "That address is not allowed")


def run(job, url, quality):
    cmd = [sys.executable, "-m", "yt_dlp", "--ignore-config", "--no-playlist",
           "--newline", "--progress", "-P", DOWNLOADS,
           "-o", "%(title).150B [%(id)s].%(ext)s",
           "--print", "after_move:FILE:%(filepath)s",
           *FORMATS[quality], "--", url]
    try:
        proc = subprocess.Popen(cmd, stdout=subprocess.PIPE,
                                stderr=subprocess.STDOUT, text=True)
        for line in proc.stdout:
            line = line.strip()
            if line.startswith("FILE:"):
                job["file"] = line[5:]
            elif line:
                job["message"] = line[-300:]
        job["state"] = "done" if proc.wait() == 0 and job["file"] else "failed"
    except Exception as e:
        job.update(state="failed", message=str(e))


@router.post("/start")
def start(req: Job):
    check_url(req.url)
    if req.quality not in FORMATS:
        raise HTTPException(400, "Unknown quality")
    if sum(j["state"] == "running" for j in jobs.values()) >= 2:
        raise HTTPException(429, "Two downloads are already running")
    job_id = uuid.uuid4().hex
    jobs[job_id] = {"state": "running", "message": "Starting", "file": None}
    threading.Thread(target=run, args=(jobs[job_id], req.url, req.quality), daemon=True).start()
    return {"id": job_id}


@router.get("/status/{job_id}")
def status(job_id: str):
    if job_id not in jobs:
        raise HTTPException(404, "Unknown job")
    return jobs[job_id]


@router.get("/file/{job_id}")
def file(job_id: str):
    path = jobs.get(job_id, {}).get("file")
    if not path or not os.path.isfile(path):
        raise HTTPException(404, "File not found")
    return FileResponse(path, filename=os.path.basename(path))


PAGE = """<!doctype html>
<meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>Video Downloader</title>
<style>
:root{color-scheme:light dark}
body{font-family:system-ui,sans-serif;max-width:36rem;margin:3rem auto;padding:0 1rem}
input,select,button{font:inherit;padding:.6rem;margin:.3rem 0;box-sizing:border-box}
input{width:100%}
#msg{overflow-wrap:anywhere}
</style>
<h1>Video Downloader</h1>
<input id="url" placeholder="Paste video URL">
<select id="q"><option>best</option><option>1080p</option><option>720p</option><option>audio</option></select>
<button id="go">Download</button>
<p id="msg"></p>
<a id="save" hidden>Save to my computer</a>
<script>
const $ = id => document.getElementById(id);
$("go").onclick = async () => {
  $("save").hidden = true; $("go").disabled = true;
  try {
    let r = await fetch("/ytdlp/start", {method:"POST",
      headers:{"Content-Type":"application/json"},
      body:JSON.stringify({url:$("url").value.trim(), quality:$("q").value})});
    let d = await r.json();
    if (!r.ok) throw new Error(d.detail);
    const id = d.id;
    do {
      await new Promise(s => setTimeout(s, 1500));
      r = await fetch("/ytdlp/status/" + id);
      d = await r.json();
      if (!r.ok) throw new Error(d.detail);
      $("msg").textContent = d.state + ": " + d.message;
    } while (d.state === "running");
    if (d.state === "done") { $("save").href = "/ytdlp/file/" + id; $("save").hidden = false; }
  } catch (e) { $("msg").textContent = e.message; }
  $("go").disabled = false;
};
</script>"""


@router.get("", response_class=HTMLResponse)
def page():
    return PAGE