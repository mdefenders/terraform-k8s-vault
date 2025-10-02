variable "compartment_id" {
  description = "The OCID of the tenancy"
  type        = string
}
variable "vault_name" {
  description = "The name of the vault"
  type        = string
}
variable "vault_type" {
  description = "The type of the vault"
  type        = string
  default     = "DEFAULT"
}
variable "dynamic_group_name" {
  description = "The name of the dynamic group for OKE nodes"
  type        = string
}
variable "cluster_ocid" {
  description = "The OCID of the OKE cluster"
  type        = string
}
variable "identity_policy_name" {
  description = "The name of the identity policy"
  type        = string
}