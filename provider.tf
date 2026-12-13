provider "aws" {
  region = var.aws_region

  default_tags {
    tags = {
      Project   = var.project_name
      ManagedBy = "Terraform"
      UseCase   = "UC09"
      Course    = "IT317E"
    }
  }
}
