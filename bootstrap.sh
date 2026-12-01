#!/bin/bash
apt-get update -y && apt-get install -y nginx awscli curl

curl -fsSL -o /tmp/amazon-ssm-agent.deb https://s3.${aws_region}.amazonaws.com/amazon-ssm-${aws_region}/latest/debian_amd64/amazon-ssm-agent.deb
dpkg -i /tmp/amazon-ssm-agent.deb
systemctl enable --now amazon-ssm-agent

mkdir -p /etc/${project}
for i in $(seq 1 30); do
  aws ssm get-parameter --region ${aws_region} --name /${project}/${environment}/db_password \
    --with-decryption --query Parameter.Value --output text > /etc/${project}/app.conf && break
  sleep 10
done
chmod 0640 /etc/${project}/app.conf

if [ -s /etc/${project}/app.conf ]; then CHARGE=oui; else CHARGE=non; fi

cat > /var/www/html/index.html <<EOF
<!doctype html>
<meta charset="utf-8">
<h1>NovaSphere - ${environment}</h1>
<p>Version : 1.4.0</p>
<p>Serveur : $(hostname)</p>
<p>Secret charge : $CHARGE</p>
EOF
systemctl enable --now nginx
