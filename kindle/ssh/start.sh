#!/bin/sh
# SSH-Autostart (dropbear aus KOReader), nur Key-Login, Port 22
cd /var/local/ssh || exit 1
iptables -C INPUT -p tcp --dport 22 -j ACCEPT 2>/dev/null || iptables -I INPUT 1 -p tcp --dport 22 -j ACCEPT
iptables -C OUTPUT -p tcp --sport 22 -j ACCEPT 2>/dev/null || iptables -I OUTPUT 1 -p tcp --sport 22 -j ACCEPT
exec ./dropbear -F -E -s -p 22 -P /var/run/dropbear_boot.pid
