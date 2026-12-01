#!/bin/sh

# 2026-08-20 02:08:34


export PATH='/tmp:/etc/storage/bin:/etc/storage:/tmp/bin:/etc:/etc/bin:/jffs:/jffs/bin:/opt/usr/sbin:/opt/usr/bin:/opt/sbin:/opt/bin:/usr/local/sbin:/usr/sbin:/usr/bin:/sbin:/bin:/media/mtd_rwfs/bin:/mnt/mmcblk0p27/bin'
export TZ=utc-8
parameter="$@"


echo="echo -e"

log_ () {
local loge=$1
P_COLOR="\e[35;1m"
B_COLOR="\e[36;1m"
RES_COLOR="\e[0m"
$echo "${B_COLOR}【"$(TZ=UTC-8 date -R +%'Y年%m月%d月 %X')"】 :${P_COLOR} ${loge}${RES_COLOR}"
logger  "${loge}"
}


SCRIPT_DIR="$(cd $(dirname $0); pwd)"

# configfile="${SCRIPT_DIR}/easytier.toml
configfile=$(echo "$parameter"| awk -F '-c' '{printf $2}')

# [ -f "$configfile" ] || configfile="/root/easytier.toml
#[ -f "${configfile}" ] || configfile=$(echo "$parameter" | awk -F '-c' '{printf $2}' |awk '{printf $1}' )

[ -f "${configfile}" ] || configfile=$(echo "$parameter" | awk -F '-c ' '{print $2; if (NF > 1) print $1}' )

if [ -n "$(echo "${parameter}"|grep -- '-c')" ] ; then
Z=$(echo ${parameter}|awk -F '-c ' '{print $2}'|awk '{print $1}' )
[ -z "$Z" ] && nic0=$(awk  '$0 ~ "dev_name = " {print $3}' "${SCRIPT_DIR}/easytier.toml" ) || nic0=$(awk  '$0 ~ "dev_name = " {print $3}' "$Z" )
nic0=${nic0/\"/}
nic0=${nic0/\"/}
[ -z "$nic0" ] && nic0='tun0'
else
if [ -n "$(echo "${parameter}"|grep -- '--dev-name ')" ] ; then
nic0=`echo ${parameter}|awk -F '--dev-name ' '{print $2}'|awk  '{print $1}'`
# nic0=$(echo ${parameter}|awk -F '--dev-name ' '{print $2; if (NF > 1 ) print $1}')
nic=""
else
nic0="tun0"
nic="--dev-name tun0"
fi

fi

info="/tmp/easytier_$nic0.info"


[ -f "$info" ] || echo "---et.sh脚本运行信息---" > "$info"
pidof_() {
    if which pgrep >/dev/null 2>&1; then
        pgrep easytier-core
    else
        pidof easytier-core
    fi
}

get_pid=$(pidof_)

[ -z "${parameter}" ] && {
log_ "去除#号可运行"
log_ "输入运行参数--dev-name <自定义网卡>  -i <虚拟ip> -n <本地网段/24> --network-name <vpn名称> --network-secret <vpn密码> -p tcp://public.easytier.top:11010"
[ -n "$get_pid" ] && kill "$get_pid"
exit 0
}
# easytier-core 上无参数，退出运行

[ "$1" = "0" ] && {


[ -n "${nic0}" ] && {
        nft delete table inet easytier_table 2>/dev/null

        iptables -D FORWARD -o ${nic0} -j ACCEPT 2>/dev/null
        iptables -D FORWARD -i ${nic0} -j ACCEPT 2>/dev/null
        iptables -D INPUT -i ${nic0} -j ACCEPT 2>/dev/null
        iptables -t nat -D POSTROUTING -o ${nic0} -j MASQUERADE 2>/dev/null
        iptables -t nat -D POSTROUTING ! -o ${nic0} -s ${ip_segment} -j MASQUERADE 2>/dev/null

        if nft list table inet fw4 >/dev/null 2>&1; then
            for chain in forward input output srcnat; do
                nft -a list chain inet fw4 $chain 2>/dev/null | grep "${nic0}" | grep -o "handle [0-9]*" | awk '{print $2}' | while read handle; do
                    nft delete rule inet fw4 $chain handle "$handle" 2>/dev/null
                done
            done
        fi

        if nft list table inet vpn_table >/dev/null 2>&1; then
            for chain in forward input output srcnat; do
                nft -a list chain inet vpn_table $chain 2>/dev/null | grep "${nic0}" | grep -o "handle [0-9]*" | awk '{print $2}' | while read handle; do
                    nft delete rule inet vpn_table $chain handle "$handle" 2>/dev/null
                done
            done
        fi

        log_ "已删除防火墙规则"
}

[ -n "$get_pid" ] && log_ "杀掉$get_pid进程"
[ -n "$get_pid" ] && kill "$get_pid"


exit 0

}


firewall_rules_() {


if [ -n "$get_pid" ] ; then

    [ "$(sysctl -n net.ipv4.ip_forward)" != "1" ] && sysctl -w net.ipv4.ip_forward=1
    [ "$(sysctl -n net.ipv6.conf.all.forwarding)" != "1" ] && sysctl -w net.ipv6.conf.all.forwarding=1
ip_segment=""
for _ in $(seq 1 10); do
    ip_segment=$(ip route | grep -E "dev.*${nic0}.*proto.*kernel|dev.*${nic0}.*scope.*link.*src" | awk '{print $1}')
    [ -n "$ip_segment" ] && break
    sleep 1
done


if [ -f "$(which nft)" ] ; then


    if  nft list table  inet fw4 2>&1 >/dev/null ;then
        nft -a list chain inet fw4 forward | grep -sq 'iifname "'${nic0}'" accept' || nft insert rule inet fw4 forward iifname ${nic0} accept comment \""${nic0}"\"
        nft -a list chain inet fw4 forward | grep -sq 'oifname "'${nic0}'" accept' || nft insert rule inet fw4 forward oifname ${nic0} accept comment \""${nic0}"\"
        nft -a list chain inet fw4 input | grep -sq 'iifname "'${nic0}'" accept' || nft insert rule inet fw4 input iifname ${nic0} accept comment \""${nic0}"\"
        nft -a list chain inet fw4 output | grep -sq 'oifname "'${nic0}'" accept' || nft insert rule inet fw4 output oifname ${nic0} accept comment \""${nic0}"\"
        nft -a list chain inet fw4 srcnat | grep -sq 'iifname "'${nic0}'" counter ' || nft insert rule inet fw4 srcnat iifname ${nic0} counter masquerade comment \""${nic0}"\" # 本机需要 masquerade
        nft -a list chain inet fw4 srcnat | grep -sq 'oifname "'${nic0}'" counter ' || nft insert rule inet fw4 srcnat oifname ${nic0} counter masquerade comment \""${nic0}"\" # 本机需要 masquerade
        nft -a list chain inet fw4 srcnat | grep -sq 'oif != "'${nic0}'" ip saddr '${ip_segment}' counter ' || nft insert rule inet fw4 srcnat oif != ${nic0} ip saddr ${ip_segment} counter masquerade comment \""${nic0}"\" # 除本机外的其他网卡，需要 masquerade
    else


    nft list table inet vpn_table >/dev/null 2>&1 || nft add table inet vpn_table
    nft list chain inet vpn_table forward >/dev/null 2>&1 || nft add chain inet vpn_table forward { type filter hook forward priority 0\; }
    nft list chain inet vpn_table input >/dev/null 2>&1 || nft add chain inet vpn_table input { type filter hook input priority filter \; policy accept \; }
    nft list chain inet vpn_table output >/dev/null 2>&1 || nft add chain inet vpn_table output { type filter hook output priority filter \; policy accept \; }
    nft list chain inet vpn_table srcnat >/dev/null 2>&1 || nft add chain inet vpn_table srcnat { type nat hook postrouting priority 100 \; }


    nft -a list chain inet vpn_table forward | grep -sq 'iifname "'${nic0}'" accept' || nft insert rule inet vpn_table forward iifname ${nic0} accept comment \""${nic0}"\"
    nft -a list chain inet vpn_table forward | grep -sq 'oifname "'${nic0}'" accept' || nft insert rule inet vpn_table forward oifname ${nic0} accept comment \""${nic0}"\"
    nft -a list chain inet vpn_table input | grep -sq 'iifname "'${nic0}'" accept' || nft insert rule inet vpn_table input iifname ${nic0} accept comment \""${nic0}"\"
#    nft -a list chain inet vpn_table input | grep -sq 'oifname "'${nic0}'" accept' || nft insert rule inet vpn_table input oifname ${nic0} accept comment \""${nic0}"\"

#    nft -a list chain inet vpn_table output | grep -sq 'iifname "'${nic0}'" accept' || nft insert rule inet vpn_table output iifname ${nic0} accept comment \""${nic0}"\"
    nft -a list chain inet vpn_table output | grep -sq 'oifname "'${nic0}'" accept' || nft insert rule inet vpn_table output oifname ${nic0} accept comment \""${nic0}"\"
    nft -a list chain inet vpn_table srcnat | grep -sq 'iifname "'${nic0}'" counter ' || nft insert rule inet vpn_table srcnat iifname ${nic0} counter masquerade comment \""${nic0}"\" # 本机需要 masquerade
    nft -a list chain inet vpn_table srcnat | grep -sq 'oifname "'${nic0}'" counter ' || nft insert rule inet vpn_table srcnat oifname ${nic0} counter masquerade comment \""${nic0}"\" # 本机需要 masquerade
    nft -a list chain inet vpn_table srcnat | grep -sq 'oif != "'${nic0}'" ip saddr '${ip_segment}' counter ' || nft insert rule inet vpn_table srcnat oif != ${nic0} ip saddr ${ip_segment} counter masquerade comment \""${nic0}"\" # 除本机外的其他网卡，需要 masquerade
#    nft -a list chain inet vpn_table srcnat | grep -sq 'iif != "'${nic0}'" ip saddr '${ip_segment}' counter ' || nft insert rule inet vpn_table srcnat iif != ${nic0} ip saddr ${ip_segment} counter masquerade comment \""${nic0}"\" # 除本机外的其他网卡，需要 masquerade

    fi






# 要删除整个规则集，请使用 nft flush ruleset 命令

    else

        iptables -C FORWARD -o ${nic0} -j ACCEPT >/dev/null 2>&1 || iptables -I FORWARD -o ${nic0} -j ACCEPT
        iptables -C FORWARD -i ${nic0} -j ACCEPT >/dev/null 2>&1 || iptables -I FORWARD -i ${nic0} -j ACCEPT
        iptables -C INPUT -i ${nic0} -j ACCEPT >/dev/null 2>&1 || iptables -I INPUT -i ${nic0} -j ACCEPT
        iptables -t nat -C POSTROUTING -o ${nic0} -j MASQUERADE >/dev/null 2>&1 || iptables -t nat -A POSTROUTING -o ${nic0} -j MASQUERADE
        iptables -t nat -C POSTROUTING ! -o ${nic0} -s ${ip_segment} -j MASQUERADE >/dev/null 2>&1 || iptables -t nat -A POSTROUTING ! -o ${nic0} -s ${ip_segment} -j MASQUERADE


    fi

fi

}






#[ -n "$(grep -- 'parameter:' "$info"|awk -F 'parameter:' '{print $2}' )" ] && old_parameter=$(grep -- 'parameter:' "$info"|awk -F 'parameter:' '{print $2}' ) || old_parameter=""

P=$(awk -F 'parameter:' '$0 ~ "parameter:" {print $2}' "$info") 2>/dev/null
[ -n "$P" ] && old_parameter="$P" || old_parameter=""
# 获取传递参数


if [ -f "${configfile}" ] ; then

#[ -n "$(grep -- 'yaml_stat:' "$info"|awk -F 'yaml_stat:' '{print $2}' )" ] && old_configfile=$(grep -- 'yaml_stat:' "$info"|awk -F 'yaml_stat:' '{print $2}') || old_configfile=""

C=$(awk -F 'yaml_stat:' '$0 ~ "yaml_stat:" {print $2}' "$info" )  2>/dev/null
[ -n "$C" ] && old_configfile="$C" || old_configfile=""
# 获取配置文件md5sum或者修改日期
([ "$parameter" = "$old_parameter" ] && [ "$(date -r ${configfile} '+%s')" = "$old_configfile" ] && [ -n "$(pidof easytier-core)" ]) && {
firewall_rules_
 exit 0
 }
else
([ "$parameter" = "$old_parameter" ] && [ -n "$(pidof easytier-core)" ]) && {
firewall_rules_
exit 0
}
fi

# 参数相同并在运行中，退出脚本

sed -i '/parameter:/d' "$info"
echo "parameter:$parameter" >> "$info"
# 并将传递参数进行记录，以便在下次运行脚本时进行对比

[ -f "$configfile" ] && sed -i '/yaml_stat:/d' "$info"
[ -f "$configfile" ] && echo "yaml_stat:$(date -r ${configfile} '+%s')" >> "$info"
# 并将修改日期进行记录，以便在下次运行脚本时进行对比


SCRIPT_DIR="$(cd $(dirname $0); pwd)"
# echo "脚本所在目录: $SCRIPT_DIR"


if [ -f "${SCRIPT_DIR}/easytier-core" ] ;then
bin="${SCRIPT_DIR}/easytier-core"
elif which easytier-core >/dev/null 2>&1 ;then
bin="$(which easytier-core)"
else
    bin=""
    ##上述目录都不存在easytier-core
fi
## 查找easytier-core文件
[ -f "${bin}" ] && [ ! -x "${bin}" ] && chmod +x "${bin}"



if [ "${bin}" = "" ] ; then

cputype_(){
cputype=$(uname -ms | tr ' ' '_' | tr '[A-Z]' '[a-z]')
[ -n "$(echo $cputype | grep -E "linux.*armv.*")" ] && cpucore="arm"
[ -n "$(echo $cputype | grep -E "linux.*armv.*"| grep ddwrt )" ] && cpucore="ddwrt-arm"
[ -n "$(echo $cputype | grep -E "linux.*armv7.*")" ] && [ -n "$(cat /proc/cpuinfo | grep vfp)" ] && [ ! -d /jffs/clash ] && cpucore="armv7"
[ -n "$(echo $cputype | grep -E "linux.*aarch64.*|linux.*armv8.*")" ] && cpucore="aarch64"
[ -n "$(echo $cputype | grep -E "linux.*86.*")" ] && cpucore="i686"
[ -n "$(echo $cputype | grep -E "linux.*86_64.*")" ] && cpucore="x86_64" 

if [ -n "$(echo $cputype | grep -E "linux.*mips.*")" ] ; then
mipstype=$(echo -n I | hexdump -o 2>/dev/null | awk '{ print substr($2,6,1); exit}') ##通过判断大小端判断mips或mipsle
[ "$mipstype" = "0" ] && cpucore="mips" || cpucore="mipsel"
fi
##判断CPU框架

hf=""
if ([ "$cpucore" = "armv7" ] || [ "$cpucore" = "arm" ]); then
  if cat /proc/cpuinfo | grep Features | grep -i 'half' >/dev/null 2>&1; then
    hf="hf"
  fi
fi
}



webpad_download_ (){ # 从网盘下载
local bin=$1

retry='--retry 3 --retry-delay 2 --retry-max-time 10'

https="http://2w.noip.cn:50000/easytier/bin/${bin}_${cpucore}${hf}
https://w.240200.xyz/easytier/bin/${bin}_${cpucore}${hf}
https://4w.lhc.cc.cd/easytier/bin/${bin}_${cpucore}${hf}"

curl="curl $retry -#fko "
    for http in $https
    do
        $curl "/tmp/$bin" "${http}"
        if [ "$?" = 0 ] ; then
            [ -f "/tmp/$bin" ] && $echo "下载成功！"
            [ -f "/tmp/$bin" ] && [ ! -x "/tmp/$bin" ] && chmod +x "/tmp/$bin"
            if [ $(($(/tmp/$bin -h 2>&1 | wc -l))) -gt 3 ] ; then
                $echo "程序与系统匹配！"
                $echo "从${http}下载的与设备匹配"
                return 0
            else
                $echo "程序与系统不匹配！"
                [ -f "/tmp/$bin" ] && rm "/tmp/$bin"  && $echo "正在删除！" 
                sleep 2 
                $echo "准备下一个地址下载..."
            fi
        else
            [ -f "/tmp/$bin" ] && rm "/tmp/$bin"  && $echo "正在删除空文件！" 
        fi
    done
}

##下载对应的执行文件


cputype_
webpad_download_ "easytier-core"
test "$?" = 0 && bin='/tmp/easytier-core' || log_ "easytier-core下载失败"

# [ ! -f "${bin}" ] && github_download_

fi



# test -n "$(uname -a | tr '[A-Z]' '[a-z]' | grep -o wrt)" && test -z "$(opkg list-installed 2>/dev/null | grep kmod-tun)" && opkg update && opkg install kmod-tun
## 判断openwrt有无安装tun模块，无就进行安装
# test ! -x "${bin}" && chmod +x "${bin}"
## 判断文件有无执行权限，无赋予运行权限

if [ -n "$(echo "${parameter}"|grep -- '-m ')" ] ; then
    m="" # 如果用户用自定义名称就不写
else # 如果用户用不自定义名称，则自动命名

    if [ -n "$(echo $(uname -ms | tr ' ' '_' | tr '[A-Z]' '[a-z]') | grep -E "linux.*mips.*")" ] ; then
        mipstype=$(echo -n I | hexdump -o 2>/dev/null | awk '{ print substr($2,6,1); exit}') ##通过判断大小端判断mips或mipsel
        [ "$mipstype" = "0" ] && m1="-m $(uname -ns | tr ' ' '_')_mips" || m1="-m $(uname -ns | tr ' ' '_')_mipsel"
    else
        m1="-m $(uname -nms | tr ' ' '_')"
    fi

m="${m1}"
fi
## 判断设备名称

if [ -n "$(echo "${parameter}"|grep -- '--machine-id ')" ] ; then
d=""
else
d1=" --machine-id $(echo "${parameter}" | awk -v RS='-' '{print $0}' | grep 'ip' | awk '{print $2}' | tr '.' '_')"
d="${d1}"
fi
## 判断参数上有无--machine-id, 无则用ip作为ID值


[ -n "$get_pid" ] && kill "$get_pid"
## 先退出旧运行参数的进程
# sleep 1

[ ! -d "/tmp/log/" ] && mkdir "/tmp/log/" # 判断是否存在log目录，否则新建

nohup=$(which nohup)



J=0

[ -f "$configfile" ] && sed -i '/configfile_path:/d' "$info"
[ -f "$configfile" ] && echo "configfile_path:${configfile}" >> "$info"
# 配制文件路径

sed -i '/bin_path:/d' "$info"
echo "bin_path:${bin}" >> "$info"
# 二进制路径

sed -i '/script_path:/d' "$info"
echo "script_path:${SCRIPT_DIR}/easytier.sh" >> "$info"

# 运行脚本路径

for i in $(seq 1 5);do

if [ -z "$(echo "$parameter" |grep -- '-c ')" ] ; then
${nohup} $bin ${nic} $@ $m  >/dev/null 2>&1 &
# 这是个脚本的核心

else
${nohup} $bin -c "${configfile}"  >/dev/null 2>&1 &
fi
sleep 1
J=$(($J+1))


#echo -n "$(date +%s)" > /tmp/start_timestamp_bin_cli
## 截取当时运行时间

get_pid=$(pidof_)

if [ -z "$get_pid" ] ; then
sed -i '/status:/d' "$info"
echo "status:failure" >> "$info"
log_ "运行失败"
sleep "$J"
continue
else



sed -i '/timestamp:/d' "$info"
echo "timestamp:$(date +%s)" >> "$info"
# 截取当时运行时间

sed -i '/status:/d' "$info"
echo "status:successfully" >> "$info"

log_  "运行成功"
firewall_rules_


fi
break
done
