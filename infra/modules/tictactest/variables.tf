variable "environment" {
  description = "Name der Umgebung (staging oder prod)."
  type        = string
}

variable "aws_region" {
  description = "Region des Learner Labs."
  type        = string
}

variable "instance_type" {
  description = "Kleine Instanz. t3.micro hat 1 GB RAM."
  type        = string
  default     = "t3.micro"
}

variable "key_name" {
  description = "Name des SSH-Schluessels im AWS-Konto."
  type        = string
}

variable "allow_ssh" {
  description = "Ob Port 22 von ssh_cidr erlaubt ist. Auf prod standardmaessig aus."
  type        = bool
  default     = false
}

variable "ssh_cidr" {
  description = "Einzige Adresse, die SSH darf, als CIDR (nur noetig wenn allow_ssh = true)."
  type        = string
  default     = null

  validation {
    condition     = !var.allow_ssh || (var.ssh_cidr != null && can(cidrnetmask(var.ssh_cidr)))
    error_message = "Wenn allow_ssh = true ist, muss ssh_cidr ein gueltiges CIDR sein (z. B. 203.0.113.10/32)."
  }
}

variable "instance_profile_name" {
  description = "Vorhandenes Lab-Profil. Es wird keine eigene IAM-Rolle angelegt."
  type        = string
  default     = "LabInstanceProfile"
}

variable "bucket_env_suffix" {
  description = "Optionales Suffix fuer S3-Buckets (leer fuer uebernommenes staging, -prod fuer prod)."
  type        = string
  default     = ""
}

variable "security_group_name_prefix" {
  description = "Optionaler name_prefix fuer die Security Group."
  type        = string
  default     = null
}

variable "termination_protection" {
  description = "AWS EC2 Termination Protection (disable_api_termination). Auf prod aktiv."
  type        = bool
  default     = false
}

variable "enable_frontend_versioning" {
  description = "Aktiviert S3-Versionierung auf dem Frontend-Bucket (auf prod zur Wiederherstellung)."
  type        = bool
  default     = false
}
