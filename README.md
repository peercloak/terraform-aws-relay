# PeerCloak customer relay (AWS)

A Terraform module that runs a PeerCloak relay in your AWS account: one instance of the relay
image, an Elastic IP and a security group. PeerCloak gets no access to your account.

For what a customer relay is, what PeerCloak can see, what is not metered and how to get your account on
the image share list, read PeerCloak's customer relay guide first.

Needs Terraform 1.5 or later, the AWS provider 5.0 or later, a public subnet, and the relay image
shared with your AWS account (give PeerCloak your 12 digit account ID).

## Deploy

Start from the example for your relay's mode: [relay](examples/relay), [exit](examples/exit) or
[both](examples/both). Copy `terraform.tfvars.example` to `terraform.tfvars` and fill it in.

1. Create the address first:

   ```sh
   terraform init
   terraform apply -target=module.relay.aws_eip.this
   terraform output public_ip
   ```

2. In PeerCloak, create the relay with the same region and mode, and with that address as
   `expected_public_ip`, so that its token works from nowhere else. Note the enrollment token, shown
   once and valid for an hour by default. Set `ami_id` to the image `image_info` names for your
   processor, or set `image_owner_account_id` and let the module look it up.

3. Create the relay:

   ```sh
   export TF_VAR_enrollment_token='pcr1_...'
   terraform apply
   ```

You can do it in one apply by creating the relay in PeerCloak first, without `expected_public_ip`.
The token then works from any address until it is used.

## What it opens

| Mode | Inbound, from any IPv4 address |
|---|---|
| `relay` | UDP and TCP 3478, UDP 49152-65535 |
| `exit` | UDP 32768-60999 |
| `both` | all of the above |

All IPv4 traffic may leave. SSH is closed unless you set `allowed_ssh_cidrs`; the module attaches
no key pair, so a login uses EC2 Instance Connect. Session Manager works without any open port
(`enable_ssm`, on by default).

## Later changes

- **The token** is needed whenever Terraform plans the instance, because the variable is checked
  every time. After the relay exists any of its earlier tokens will do: a different value changes
  nothing. `terraform destroy` needs none.
- **A new image or a new token never changes a running relay.** `ami_id` and the startup settings
  are read when the instance is created.
- **To replace the instance** (a new image, or a lost machine), issue a new enrollment token for the
  relay and run:

  ```sh
  export TF_VAR_enrollment_token='pcr1_...'
  terraform apply -replace=module.relay.aws_instance.this
  ```

  The Elastic IP stays. For an exit relay the new instance registers a new node, which takes the
  old one's place.
- Changing `subnet_id` or `vpc_id` replaces the instance too, so it also needs a new token.
- Changing `instance_type` stops and starts the instance. Changing `architecture` needs `-replace`.

## Secrets

The token is in the instance's user data for as long as the instance exists, where anyone in the
account with `ec2:DescribeInstanceAttribute` on it can read it, and in any plan you save with
`terraform plan -out`. It is not in the Terraform state: the AWS provider keeps only a hash of the
user data. It works once and expires, so it is worthless once the relay has enrolled. Keep saved
plans somewhere only the people who run Terraform can read.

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

## Checking the module

`scripts/test-relay-module.sh` formats, validates and tests it against a mocked AWS provider. It
creates nothing.
