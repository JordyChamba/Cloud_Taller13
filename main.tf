provider "aws" {
  region = "us-east-1"
}

# Instancias EC2 (solo usan el primer Security Group)
resource "aws_security_group" "mi-sg-efs-instancias-14" {
  name        = "mi-security-group-terraform-efs"
  description = "Security group para el servicio EFS"
  vpc_id      = "vpc-0b4e3ec247ede4cc9"
}

# Security Group para EFS (NFS puerto 2049)
resource "aws_security_group" "mi-sg-efs-14" {
  name        = "mi-security-group-terraform-efs-14"
  description = "Security group para el servicio EFS"
  vpc_id      = "vpc-0b4e3ec247ede4cc9"
}

# Reglas SG instancias
# Entrada
# entrada SSH
resource "aws_vpc_security_group_ingress_rule" "entrada_ssh_instancias-14" {
  security_group_id = aws_security_group.mi-sg-efs-instancias-14.id
  ip_protocol       = "tcp"
  from_port         = 22
  to_port           = 22
  cidr_ipv4         = "0.0.0.0/0"
}

# Salida
# Salida a EFS 2049
resource "aws_vpc_security_group_egress_rule" "salida_EFS-14" {
  security_group_id            = aws_security_group.mi-sg-efs-instancias-14.id
  ip_protocol                  = "tcp"
  from_port                    = 2049
  to_port                      = 2049
  # Destino
  referenced_security_group_id = aws_security_group.mi-sg-efs-14.id
}

# Salida a Internet, all trafic
resource "aws_vpc_security_group_egress_rule" "salida_internet-14" {
  security_group_id = aws_security_group.mi-sg-efs-instancias-14.id
  ip_protocol       = "-1"
  # Destino
  cidr_ipv4         = "0.0.0.0/0"
}

# Reglas SG EFS
# Entrada
# Regla entrada EFS 2049
resource "aws_vpc_security_group_ingress_rule" "entrada_EFS-14" {
  security_group_id            = aws_security_group.mi-sg-efs-14.id
  ip_protocol                  = "tcp"
  from_port                    = 2049
  to_port                      = 2049
  # Origen
  referenced_security_group_id = aws_security_group.mi-sg-efs-instancias-14.id
}

# Salida
# No se requiere reglas de salida

# Sistema de archivos EFS

resource "aws_efs_file_system" "mi_efs" {
  creation_token = "mi-efs-taller13"

  tags = {
    Name = "mi-efs-taller13"
  }
}

# Obtener las subredes de la VPC
data "aws_subnets" "vpc_subnets" {
  filter {
    name   = "vpc-id"
    values = ["vpc-0b4e3ec247ede4cc9"]
  }
}

# Mount Targets (en 2 subredes distintas)
resource "aws_efs_mount_target" "efs_mt_1" {
  file_system_id  = aws_efs_file_system.mi_efs.id
  subnet_id       = data.aws_subnets.vpc_subnets.ids[0]
  security_groups = [aws_security_group.mi-sg-efs-14.id]
}

resource "aws_efs_mount_target" "efs_mt_2" {
  file_system_id  = aws_efs_file_system.mi_efs.id
  subnet_id       = data.aws_subnets.vpc_subnets.ids[1]
  security_groups = [aws_security_group.mi-sg-efs-14.id]
}

# Instancias EC2 (Amazon Linux, t2.medium)
data "aws_ami" "amazon_linux" {
  most_recent = true
  owners      = ["amazon"]

  filter {
    name   = "name"
    values = ["al2023-ami-2023.*-x86_64"]
  }
}

resource "aws_instance" "ec2_efs_1" {
  ami                    = data.aws_ami.amazon_linux.id
  instance_type          = "t2.medium"
  key_name               = "mi-primera-llaves-jc"
  subnet_id              = data.aws_subnets.vpc_subnets.ids[0]
  vpc_security_group_ids = [aws_security_group.mi-sg-efs-instancias-14.id]

  user_data = <<-EOF
              #!/bin/bash
              yum update -y
              yum install -y amazon-efs-utils
              mkdir -p /mnt/efs
              mount -t efs -o tls ${aws_efs_file_system.mi_efs.id}:/ /mnt/efs
              EOF

  depends_on = [aws_efs_mount_target.efs_mt_1]

  tags = {
    Name = "ec2-efs-1"
  }
}

resource "aws_instance" "ec2_efs_2" {
  ami                    = data.aws_ami.amazon_linux.id
  instance_type          = "t2.medium"
  key_name               = "mi-primera-llaves-jc"
  subnet_id              = data.aws_subnets.vpc_subnets.ids[1]
  vpc_security_group_ids = [aws_security_group.mi-sg-efs-instancias-14.id]

  user_data = <<-EOF
              #!/bin/bash
              yum update -y
              yum install -y amazon-efs-utils
              mkdir -p /mnt/efs
              mount -t efs -o tls ${aws_efs_file_system.mi_efs.id}:/ /mnt/efs
              EOF

  depends_on = [aws_efs_mount_target.efs_mt_2]

  tags = {
    Name = "ec2-efs-2"
  }
}
