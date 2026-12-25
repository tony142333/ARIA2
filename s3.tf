provider "aws" {
  alias  = "s3_region"
  region = "ap-south-2"
}

resource "aws_s3_object" "ytdlp_page" {
  provider    = aws.s3_region
  bucket      = "mybuckets123tarunv7"
  key         = "scripts/ytdlp_page.py"
  source      = "${path.module}/ytdlp_page.py"
  source_hash = filemd5("${path.module}/ytdlp_page.py")
}