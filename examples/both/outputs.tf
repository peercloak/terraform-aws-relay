output "public_ip" {
  value = module.relay.public_ip
}

output "instance_id" {
  value = module.relay.instance_id
}

output "security_group_id" {
  value = module.relay.security_group_id
}
