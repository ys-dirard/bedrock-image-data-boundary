#!/bin/bash
# vpc_up.sh で作ったものを消す（VPC エンドポイント → SG → サブネット → VPC、バケットは中身ごと）
set -uo pipefail
R=ap-northeast-1; source ids.env
aws ec2 delete-vpc-endpoints --region $R --vpc-endpoint-ids $EPB $EPS
for i in $(seq 1 30); do n=$(aws ec2 describe-vpc-endpoints --region $R --filters Name=vpc-id,Values=$VPC Name=vpc-endpoint-state,Values=available,deleting,pending --query 'length(VpcEndpoints)'); [ "$n" = 0 ] && break; sleep 10; done
for i in $(seq 1 30); do n=$(aws ec2 describe-network-interfaces --region $R --filters Name=vpc-id,Values=$VPC --query 'length(NetworkInterfaces)'); [ "$n" = 0 ] && break; echo "ENI 残り $n"; sleep 10; done
aws ec2 delete-security-group --region $R --group-id $SG
aws ec2 delete-subnet --region $R --subnet-id $S1; aws ec2 delete-subnet --region $R --subnet-id $S2
aws ec2 delete-vpc --region $R --vpc-id $VPC
aws s3 rb s3://$BUCKET --force
echo "残り: $(aws ec2 describe-vpcs --region $R --filters Name=tag:article,Values=jawsdays-b --query 'length(Vpcs)') VPC, $(aws ec2 describe-vpc-endpoints --region $R --filters Name=tag:article,Values=jawsdays-b Name=vpc-endpoint-state,Values=available,pending --query 'length(VpcEndpoints)') endpoints"
