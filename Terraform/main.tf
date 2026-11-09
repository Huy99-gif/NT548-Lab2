# 1. VPC + Subnets + Internet Gateway + Default SG
module "vpc" {
  source = "./module/vpc"

  name                     = var.project_name
  vpc_cidr                 = var.vpc_cidr
  public_subnet_cidr       = var.public_subnet_cidr
  private_subnet_cidr      = var.private_subnet_cidr
  az                       = "${var.region}a"
  flow_log_destination_arn = module.flow_logs.log_group_arn
  flow_log_role_arn        = module.flow_logs.role_arn
}

# 2. VPC Flow Logs -> CloudWatch Logs (mã hóa KMS) - đáp ứng Checkov CKV2_AWS_11
module "flow_logs" {
  source = "./module/flow_logs"

  name = var.project_name
}
# 3. NAT Gateway (nằm ở Public Subnet)
module "nat" {
  source = "./module/nat"

  name             = var.project_name
  public_subnet_id = module.vpc.public_subnet_id

  depends_on = [module.vpc] # đảm bảo IGW đã gắn vào VPC
}

# 4. Route Tables (Public -> IGW, Private -> NAT)
module "route_tables" {
  source = "./module/route_tables"

  name              = var.project_name
  vpc_id            = module.vpc.vpc_id
  igw_id            = module.vpc.igw_id
  nat_gateway_id    = module.nat.nat_gateway_id
  public_subnet_id  = module.vpc.public_subnet_id
  private_subnet_id = module.vpc.private_subnet_id
}

# 5. Security Groups
module "security_group" {
  source = "./module/security_group"

  name   = var.project_name
  vpc_id = module.vpc.vpc_id
  my_ip  = var.my_ip
}

# 6. IAM Role (SSM) gắn cho EC2 - đáp ứng Checkov CKV2_AWS_41
module "iam" {
  source = "./module/iam"

  name = var.project_name
}

# 7. EC2
module "public_ec2" {
  source = "./module/ec2"

  name                 = "${var.project_name}-public-ec2"
  ami_id               = var.ami_id
  instance_type        = var.instance_type
  subnet_id            = module.vpc.public_subnet_id
  sg_id                = module.security_group.public_sg_id
  key_name             = var.key_name
  iam_instance_profile = module.iam.instance_profile_name
}

module "private_ec2" {
  source = "./module/ec2"

  name                 = "${var.project_name}-private-ec2"
  ami_id               = var.ami_id
  instance_type        = var.instance_type
  subnet_id            = module.vpc.private_subnet_id
  sg_id                = module.security_group.private_sg_id
  key_name             = var.key_name
  iam_instance_profile = module.iam.instance_profile_name

  # Private route table (-> NAT) phải xong trước khi tạo instance
  depends_on = [module.route_tables]
}
