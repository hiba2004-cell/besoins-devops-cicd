variable "region" {
  type    = string
  default = "eu-west-3"
}
variable "key_name" {
  type        = string
  description = "Paire de clés EC2 existante"
}
variable "admin_cidr" {
  type        = string
  description = "Votre IP publique en /32"
}
variable "github_hook_cidrs" {
  type    = list(string)
  default = ["192.30.252.0/22", "185.199.108.0/22", "140.82.112.0/20", "143.55.64.0/20"]
}
