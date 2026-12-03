output "public_ip" {
  description = "The relay's Elastic IP. Give it to PeerCloak as expected_public_ip when creating the relay."
  value       = aws_eip.this.public_ip
}

output "instance_id" {
  description = "The relay's EC2 instance."
  value       = aws_instance.this.id
}

output "security_group_id" {
  description = "The relay's security group."
  value       = aws_security_group.this.id
}
