variable "name" {
  type        = string
  description = "Names the AWS resources, for example the relay's name in PeerCloak."

  validation {
    condition     = can(regex("^[A-Za-z0-9][A-Za-z0-9._-]{0,47}$", var.name))
    error_message = "name must be 1 to 48 letters, digits, dots, underscores or hyphens, starting with a letter or digit."
  }
}

variable "mode" {
  type        = string
  description = "The relay's mode in PeerCloak: relay, exit or both. It decides which ports are opened, so it must match."

  validation {
    condition     = contains(["relay", "exit", "both"], var.mode)
    error_message = "mode must be relay, exit or both."
  }
}

variable "controller_url" {
  type        = string
  description = "The PeerCloak controller, for example https://api.example.com."

  validation {
    condition     = can(regex("^https://[A-Za-z0-9.-]+(:[0-9]{1,5})?/?$", var.controller_url))
    error_message = "controller_url must be an https URL with a host and no path, such as https://api.example.com."
  }
}

variable "enrollment_token" {
  type        = string
  sensitive   = true
  nullable    = false
  default     = ""
  description = <<-EOT
    The relay's single-use enrollment token. Required whenever the instance is planned, but only
    used when it is created: a later apply ignores a different value. Leave it empty only to
    create the Elastic IP first, with -target. It is not in the state (the AWS provider keeps a
    hash of the user data); a saved plan holds it.
  EOT

  validation {
    condition     = var.enrollment_token == "" || can(regex("^pcr1_[A-Za-z0-9_-]{43}$", var.enrollment_token))
    error_message = "enrollment_token is not a PeerCloak relay enrollment token (pcr1_ followed by 43 characters)."
  }
}

variable "vpc_id" {
  type        = string
  description = "The VPC of the subnet."
}

variable "subnet_id" {
  type        = string
  description = "A public subnet: one whose route table sends traffic to an internet gateway."
}

variable "architecture" {
  type        = string
  default     = "amd64"
  description = "Processor of the instance and its image: amd64 or arm64."

  validation {
    condition     = contains(["amd64", "arm64"], var.architecture)
    error_message = "architecture must be amd64 or arm64."
  }
}

variable "ami_id" {
  type        = string
  default     = null
  description = <<-EOT
    The relay image, as image_info gave it when the relay was created. Empty looks up the newest
    image that image_owner_account_id has shared with your account. Used when the instance is
    created: to move to another image, issue a new enrollment token and replace the instance.
  EOT

  validation {
    condition     = var.ami_id == null || can(regex("^ami-[0-9a-f]{8,17}$", var.ami_id))
    error_message = "ami_id must be an AMI ID such as ami-0123456789abcdef0."
  }
}

variable "image_owner_account_id" {
  type        = string
  default     = null
  description = "The AWS account that publishes the relay image. Needed when ami_id is not set."

  validation {
    condition     = var.image_owner_account_id == null || can(regex("^[0-9]{12}$", var.image_owner_account_id))
    error_message = "image_owner_account_id must be a 12 digit AWS account ID."
  }
}

variable "instance_type" {
  type        = string
  default     = null
  description = "EC2 instance type. Empty means t3.small for amd64 and t4g.small for arm64."
}

variable "allowed_ssh_cidrs" {
  type        = list(string)
  default     = []
  nullable    = false
  description = "IPv4 ranges that may reach SSH, for EC2 Instance Connect. Empty opens no SSH port."

  validation {
    condition     = alltrue([for c in var.allowed_ssh_cidrs : can(cidrnetmask(c))])
    error_message = "allowed_ssh_cidrs must be IPv4 ranges such as 203.0.113.7/32."
  }
}

variable "enable_ssm" {
  type        = bool
  default     = true
  nullable    = false
  description = "Give the instance a role for AWS Systems Manager (Session Manager), and no other permission."
}

variable "tags" {
  type        = map(string)
  default     = {}
  nullable    = false
  description = "Tags for every resource that can carry them."
}
