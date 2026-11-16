terraform {
  backend "s3" {
    bucket       = "tammclaughlin-ftplab-tfstate"
    key          = "bootstrap/terraform.tfstate"
    region       = "eu-west-2"
    use_lockfile = true
  }
}
