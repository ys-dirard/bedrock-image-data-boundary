#!/bin/bash
# 構成③のリソースを作る（東京）。作った ID は ids.env に書き、vpc_down.sh で消す
set -euo pipefail
R=ap-northeast-1; T='ResourceType=%s,Tags=[{Key=article,Value=jawsdays-b},{Key=Name,Value=jawsdays-b}]'
A=$(aws sts get-caller-identity --query Account --output text); B=jawsdays-b-$A-apne1
: > ids.env
VPC=$(aws ec2 create-vpc --region $R --cidr-block 10.42.0.0/16 --tag-specifications "$(printf "$T" vpc)" --query Vpc.VpcId --output text); echo VPC=$VPC >> ids.env
aws ec2 modify-vpc-attribute --region $R --vpc-id $VPC --enable-dns-support '{"Value":true}'
aws ec2 modify-vpc-attribute --region $R --vpc-id $VPC --enable-dns-hostnames '{"Value":true}'
S1=$(aws ec2 create-subnet --region $R --vpc-id $VPC --cidr-block 10.42.1.0/24 --availability-zone ${R}a --tag-specifications "$(printf "$T" subnet)" --query Subnet.SubnetId --output text); echo S1=$S1 >> ids.env
S2=$(aws ec2 create-subnet --region $R --vpc-id $VPC --cidr-block 10.42.2.0/24 --availability-zone ${R}c --tag-specifications "$(printf "$T" subnet)" --query Subnet.SubnetId --output text); echo S2=$S2 >> ids.env
SG=$(aws ec2 create-security-group --region $R --vpc-id $VPC --group-name jawsdays-b --description "jawsdays-b endpoint and cloudshell" --tag-specifications "$(printf "$T" security-group)" --query GroupId --output text); echo SG=$SG >> ids.env
aws ec2 authorize-security-group-ingress --region $R --group-id $SG --protocol tcp --port 443 --cidr 10.42.0.0/16 > /dev/null
RT=$(aws ec2 describe-route-tables --region $R --filters Name=vpc-id,Values=$VPC Name=association.main,Values=true --query 'RouteTables[0].RouteTableId' --output text); echo RT=$RT >> ids.env
EPB=$(aws ec2 create-vpc-endpoint --region $R --vpc-id $VPC --vpc-endpoint-type Interface --service-name com.amazonaws.$R.bedrock-runtime --subnet-ids $S1 $S2 --security-group-ids $SG --private-dns-enabled --tag-specifications "$(printf "$T" vpc-endpoint)" --query VpcEndpoint.VpcEndpointId --output text); echo EPB=$EPB >> ids.env
EPS=$(aws ec2 create-vpc-endpoint --region $R --vpc-id $VPC --vpc-endpoint-type Gateway --service-name com.amazonaws.$R.s3 --route-table-ids $RT --tag-specifications "$(printf "$T" vpc-endpoint)" --query VpcEndpoint.VpcEndpointId --output text); echo EPS=$EPS >> ids.env
aws s3api create-bucket --region $R --bucket $B --create-bucket-configuration LocationConstraint=$R > /dev/null
aws s3api put-bucket-tagging --bucket $B --tagging 'TagSet=[{Key=article,Value=jawsdays-b}]'
aws s3api put-public-access-block --bucket $B --public-access-block-configuration BlockPublicAcls=true,IgnorePublicAcls=true,BlockPublicPolicy=true,RestrictPublicBuckets=true
echo BUCKET=$B >> ids.env; echo CREATED_AT=$(date -u +%FT%TZ) >> ids.env
cat ids.env
