output "vpc_id" {
  description = "VPC ID."
  value       = aws_vpc.this.id
}

output "private_subnet_ids" {
  description = "Private subnet IDs, one per AZ. Nodes run here."
  value       = aws_subnet.private[*].id
}

output "public_subnet_ids" {
  description = "Public subnet IDs, one per AZ. Load balancers and NAT only."
  value       = aws_subnet.public[*].id
}

output "vpc_cidr" {
  description = "VPC IPv4 range."
  value       = aws_vpc.this.cidr_block
}
