# PeerCloak customer relay on AWS

Use this Terraform module to run a relay, an exit node, or both in your own AWS account. You operate the instance and pay the AWS charges. This self-deployed option uses your AWS credentials locally and grants PeerCloak no role in your account. If devices cannot connect directly and your relay is unavailable, they may use PeerCloak's shared relay.

## Deploy

You need Terraform 1.5 or later, the AWS provider 5.0 or later, a public subnet, and access to the relay image in your region. To request image access, send your 12-digit AWS account ID to support@peercloak.com.

1. Open the example for [relay](examples/relay), [exit](examples/exit), or [both](examples/both). Copy `terraform.tfvars.example` to `terraform.tfvars` and set the values for your environment.
2. In that example directory, reserve your address:

   ```sh
   terraform init
   terraform apply -target=module.relay.aws_eip.this
   terraform output public_ip
   ```

3. In the dashboard, add the relay with that public address and the same region and mode. Use the image ID for your region and architecture, or supply the image owner's AWS account ID for lookup. Store the enrollment token securely and supply it as `TF_VAR_enrollment_token` when running `terraform apply`. Check that the relay appears online.

## What it opens

| Mode | Inbound, from any IPv4 address |
|---|---|
| `relay` | UDP and TCP 3478, UDP 49152-65535 |
| `exit` | UDP 32768-60999 |
| `both` | all of the above |

All IPv4 traffic may leave. SSH is closed unless you set `allowed_ssh_cidrs`; the module attaches
no key pair, so a login uses EC2 Instance Connect. Session Manager works without any open port
(`enable_ssm`, on by default).

## Replace or remove an instance

To replace an instance, choose **Re-enroll** in the dashboard and supply the fresh token before running `terraform apply -replace=module.relay.aws_instance.this`. The Elastic IP stays with the deployment. A new image or token alone does not update a running instance. Changing subnet or VPC also requires a fresh token. An instance type change stops and starts the instance. An architecture change requires explicit replacement.

Terraform plans for the instance require a nonempty token value, including after enrollment. Restrict access to saved plans and EC2 user data because they can contain the token. Keep credentials out of version control and shell history.

To decommission, delete the relay in the dashboard and run `terraform destroy` in its deployment directory. Destroy does not require an enrollment token. Dashboard deletion stops new credentials. Existing credentials can open connections for up to 1 hour, and established connections can continue for up to 24 hours. Terminate the instance to stop forwarding sooner.

## Inputs

| Name | Default | Meaning |
|---|---|---|
| `name` | required | Names the AWS resources |
| `mode` | required | `relay`, `exit` or `both`; must match the relay in PeerCloak |
| `controller_url` | required | The PeerCloak controller, `https://` and a host |
| `vpc_id`, `subnet_id` | required | A public subnet and its VPC |
| `enrollment_token` | `""` | The relay's token; sensitive |
| `architecture` | `amd64` | `amd64` or `arm64` |
| `ami_id` | looked up | The relay image |
| `image_owner_account_id` | none | The publishing account, needed without `ami_id` |
| `instance_type` | `t3.small` or `t4g.small` | By architecture |
| `allowed_ssh_cidrs` | `[]` | IPv4 ranges that may reach SSH |
| `enable_ssm` | `true` | A role for Session Manager only |
| `tags` | `{}` | Tags for every resource that can carry them |

## Outputs

| Name | Meaning |
|---|---|
| `public_ip` | The Elastic IP |
| `instance_id` | The instance |
| `security_group_id` | The security group |
