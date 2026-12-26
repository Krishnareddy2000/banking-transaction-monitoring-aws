variable "aws_region" {
  type    = string
  default = "ca-central-1"
}

variable "alert_email" {
  type = string
}

variable "high_value_threshold" {
  type    = string
  default = "10000"
}
