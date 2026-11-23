output "vpc_id" {
  value = module.vpc.vpc_id
}

output "nat_gateway_id" {
  value = module.nat.nat_gateway_id
}

output "public_ec2_public_ip" {
  value = module.public_ec2.public_ip
}

output "public_ec2_private_ip" {
  value = module.public_ec2.private_ip
}

output "private_ec2_private_ip" {
  value = module.private_ec2.private_ip
}

output "ssh_public_ec2" {
  value = "ssh -i <path-to-key>.pem ubuntu@${module.public_ec2.public_ip}"
}

output "ssh_private_ec2_via_public" {
  value = "ssh -i <path-to-key>.pem -J ubuntu@${module.public_ec2.public_ip} ubuntu@${module.private_ec2.private_ip}"
}

output "nat_public_ip" {
  value = module.nat.nat_public_ip
}

output "flow_log_group" {
  value = module.flow_logs.log_group_name
}

#