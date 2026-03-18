output "vpc_id" {
  description = "VPC ID"
  value       = aws_vpc.main.id
}

output "public_subnet_ids" {
  description = "Public subnet IDs"
  value       = [for s in aws_subnet.public : s.id]
}

output "private_subnet_ids" {
  description = "Private subnet IDs"
  value       = [for s in aws_subnet.private : s.id]
}

output "db_subnet_group_name" {
  description = "RDS DB subnet group name"
  value       = aws_db_subnet_group.main.name
}

output "db_endpoint" {
  description = "Placeholder for RDS endpoint (create RDS separately or in this module)"
  value       = ""
}

output "nat_gateway_ip" {
  description = "NAT gateway public IP"
  value       = aws_eip.nat.public_ip
}
