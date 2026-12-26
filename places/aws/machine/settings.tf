variable "what" {
  type        = string
  description = "The thing this machine is for. Everything here is named after it."
}

variable "bucket" {
  type        = string
  description = "Holds OpenTofu's notes and a copy of the data of each thing. The scripts in shared set it."
}

variable "on" {
  type        = bool
  description = "Whether the machine exists. Everything else here always does and costs nothing."
}

variable "own_rights" {
  type        = bool
  description = "Whether the thing has rights of its own on AWS. Its folder accounts makes a policy with its name."
}

variable "machine_type" {
  type        = string
  description = "From aws.tfvars in the folder of the thing."
}

variable "disk_gb" {
  type        = number
  description = "From aws.tfvars in the folder of the thing."
}

provider "aws" {
  region = "us-east-1"
}
