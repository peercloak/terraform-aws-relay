variable "region" {
  type        = string
  description = "The relay's region, as given to PeerCloak."
}

variable "name" {
  type = string
}

variable "controller_url" {
  type = string
}

variable "enrollment_token" {
  type        = string
  sensitive   = true
  default     = ""
  description = "Pass it as TF_VAR_enrollment_token rather than writing it in a file."
}

variable "vpc_id" {
  type = string
}

variable "subnet_id" {
  type = string
}

variable "architecture" {
  type    = string
  default = "amd64"
}

variable "ami_id" {
  type    = string
  default = null
}

variable "image_owner_account_id" {
  type    = string
  default = null
}

variable "tags" {
  type        = map(string)
  description = "Tags for every resource."
}
