# Terraform OCI KMS Vault + OKE Access Module

## Overview

This Terraform module provisions an OCI KMS Vault and the minimal IAM constructs to allow (intended) Oracle Kubernetes
Engine (OKE) worker nodes (or other compute instances) to read secrets from that vault using Instance (Dynamic Group)
policies.

Resources created:

- `oci_kms_vault` (KMS Vault) with configurable name and type (DEFAULT or VIRTUAL_PRIVATE)
- `oci_identity_dynamic_group` (Dynamic Group for instances) with a matching rule you supply indirectly via
  `cluster_ocid` (see Important Notes)
- `oci_identity_policy` (IAM Policy) granting the dynamic group permission to use the secret-family across the tenancy

Outputs expose the vault OCID and its management endpoint for subsequent secret / key provisioning steps.

> IMPORTANT: This module does NOT currently create keys or secrets; it only creates the vault + access scaffolding.

## Resource Diagram (Conceptual)

```mermaid
graph TD;
    A[OKE Nodes / Instances] -- Instance Principals --> B[Dynamic Group]
    B -- policy: use secret-family --> C[KMS Vault]
```

## Files

- `main.tf` – Declares vault, dynamic group, and IAM policy.
- `variables.tf` – Module input variables.
- `outputs.tf` – Exposes vault OCID and management endpoint.
- `versions.tf` – Required provider (OCI 7.4.0) declaration.

## Inputs

| Name               | Type   | Required | Default                  | Description                                                                     |
|--------------------|--------|----------|--------------------------|---------------------------------------------------------------------------------|
| compartment_id     | string | Yes      | n/a                      | OCID of the compartment where the vault, dynamic group, and policy will reside. |
| vault_name         | string | Yes      | n/a                      | Display name for the KMS Vault.                                                 |
| vault_type         | string | No       | "DEFAULT"                | Vault type: `DEFAULT` or `VIRTUAL_PRIVATE`.                                     |
| dynamic_group_name | string | No       | "OKE-Nodes-DynamicGroup" | Name of the dynamic group granted secret access.                                |
| cluster_ocid       | string | Yes      | n/a                      | Currently used in the dynamic group matching rule (see Important Notes).        |

## Outputs

| Name                | Description                                                    |
|---------------------|----------------------------------------------------------------|
| vault_ocid          | The OCID of the created KMS Vault.                             |
| management_endpoint | The management endpoint URL of the vault (for API operations). |

## Usage Example

```hcl
terraform {
  required_version = ">= 1.5.0"
  required_providers {
    oci = {
      source  = "oracle/oci"
      version = "7.4.0"
    }
  }
}

provider "oci" {
  # Configure via environment variables or ~/.oci/config
}

module "kms_vault" {
  source = "github.com/your-org/terraform-oci-k8s-vault" # adjust to your VCS or registry source

  compartment_id     = var.compartment_id
  vault_name         = "prod-vault"
  vault_type         = "DEFAULT"
  dynamic_group_name = "OKE-Nodes-DG"
  cluster_ocid       = var.cluster_ocid
}

# Example usage of outputs
data "oci_kms_vault" "lookup" {
  # (Optional) could reference module outputs for further data sources
  vault_id = module.kms_vault.vault_ocid
}
```

### Example `terraform.tfvars`

```hcl
compartment_id     = "ocid1.compartment.oc1..aaaa..."
cluster_ocid = "ocid1.cluster.oc1..bbbb..." # See notes below
vault_name         = "team-vault"
vault_type         = "DEFAULT"
dynamic_group_name = "OKE-Nodes-DG"
```

## Important Notes & Caveats

1. Dynamic Group Matching Rule: The current rule in `main.tf` is:

   ```hcl
   matching_rule = "ALL {instance.compartment.id = '${var.cluster_ocid}'}"
   ```

   This appears to treat `cluster_ocid` as a _compartment OCID_, which is likely incorrect if you are passing an OKE
   Cluster OCID (whose prefix is usually `ocid1.cluster...`). For a typical OKE worker node permission pattern you may
   instead want something like:

    - Match on the compartment that contains your worker nodes:

      ```
      ALL {instance.compartment.id = "ocid1.compartment.oc1..xyz"}
      ```

    - Or constrain further with shape / tag conditions as needed.

   Consider adjusting the variable name (e.g., `worker_nodes_compartment_ocid`) and the matching rule to reflect actual
   intent.

2. Policy Scope: The policy grants `use secret-family in tenancy`. This allows operations across secret-related
   resources. Restrict scope if you need least privilege (e.g., limit to specific compartment).

3. Vault Type: Use `VIRTUAL_PRIVATE` only if you require a virtual private vault (higher isolation & cost). Default
   vault type is adequate for many scenarios.

4. No Key Creation: You must create keys/secrets separately (either Terraform resources like `oci_kms_key` /
   `oci_secrets_secret` or manual console actions).

5. IAM Propagation: After apply, dynamic group & policy changes can take a few minutes to propagate—plan for a short
   delay before nodes can access secrets.

## Authentication Options

You can authenticate the OCI provider via:

- Environment variables: `TF_VAR_tenancy_ocid` etc., or standard provider variables.
- `~/.oci/config` with a profile and using `config_file_profile` in the provider.
- Instance principals (if running Terraform from an OCI compute instance with appropriate policies).

Minimal environment variable example:

```bash
export TF_VAR_compartment_id="ocid1.compartment.oc1..xyz"
export TF_VAR_cluster_ocid="ocid1.cluster.oc1..abc"
```

## Operations

```bash
terraform init
terraform plan -out plan.tfplan
terraform apply plan.tfplan
# ... later
terraform destroy
```

## Testing & Validation

Basic checks:

- `terraform validate` should pass.
- `terraform plan` should show creation of 1 vault, 1 dynamic group, 1 policy.
- After apply, confirm vault existence with: `oci kms management vault get --vault-id <vault_ocid>` (or via Console).

## Troubleshooting

| Symptom                               | Possible Cause                              | Resolution                                                               |
|---------------------------------------|---------------------------------------------|--------------------------------------------------------------------------|
| Dynamic group not affecting instances | Incorrect matching rule                     | Adjust rule to reference correct compartment or attributes.              |
| Access denied when fetching secrets   | IAM propagation delay or wrong policy scope | Wait a few minutes; verify policy statements & dynamic group membership. |
| Vault creation fails                  | Wrong compartment or permissions            | Ensure caller has `manage vaults` in the compartment or tenancy.         |

## Recommended Improvements (Roadmap)

1. Correct / parameterize the dynamic group matching rule (e.g., accept a full rule string variable).
2. Optional creation of KMS keys and secrets in the same module (behind feature flags).
3. Tagging support via `freeform_tags` / `defined_tags` variables.
4. Optional policy scoping to a specific compartment (variable toggle).
5. Add example for integrating with Kubernetes secret CSI driver / external secret operator.
6. Add unit tests using `terraform validate` + `terraform plan` in CI.

## Security Considerations

- Principle of least privilege: Narrow policy statements to necessary compartments.
- Audit: Enable OCI Audit logs; consider logging secret read events.
- Separation of duties: Manage key creation/rotation separately from application teams.

## Versioning

Provider pinned to `oracle/oci` `7.4.0` in `versions.tf`. Add or adjust a Terraform CLI `required_version` as needed for
your environment.

## License

MIT (see [LICENSE.md](./LICENSE.md)).

## Contributing

1. Fork & branch.
2. Run `terraform fmt -recursive` and `terraform validate`.
3. Open a PR with a clear description & rationale.

## Disclaimer

Provided "as is" without warranties. Review and adapt IAM & security configurations before production use.
