output "management_endpoint" {
  value = oci_kms_vault.itde_vault.management_endpoint
  description = "The management endpoint of the KMS vault"
}
output "vault_ocid" {
  value = oci_kms_vault.itde_vault.id
}