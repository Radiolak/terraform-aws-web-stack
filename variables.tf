variable "project" {
  description = "Nom du projet, utilise dans les noms et le chemin du secret"
  type        = string
  default     = "novasphere"
}

variable "environment" {
  description = "dev ou prod"
  type        = string

  validation {
    condition     = contains(["dev", "prod"], var.environment)
    error_message = "environment doit valoir dev ou prod."
  }
}

variable "aws_region" {
  description = "Region lue par le script de demarrage"
  type        = string
  default     = "us-east-1"
}

variable "vpc_id" {
  description = "VPC de l'environnement"
  type        = string
}

variable "subnet_ids" {
  description = "Subnets publics, sur deux zones au moins"
  type        = list(string)

  validation {
    condition     = length(var.subnet_ids) >= 2
    error_message = "Il faut au moins deux subnets."
  }
}

variable "ami_id" {
  description = "AMI Debian des instances"
  type        = string
}

variable "instance_type" {
  description = "Type des instances web"
  type        = string
  default     = "t3.micro"
}

variable "instance_profile_name" {
  description = "Profil d'instance qui permet de lire le secret"
  type        = string
  default     = "LabInstanceProfile"
}
