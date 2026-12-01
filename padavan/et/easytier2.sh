#!/bin/sh

# 脚本适合于 padavan 和 openwrt 运行
# 脚本全自动为下载easytier-core和easytier-cli
# 脚本只适合于easytier v2,不兼容easytier v1
# 脚本默认使用官方公共服务器，不写-p 参数直接使用官方公共服务器

# 脚本说明：EasyTier 一键安装启动脚本
# 功能：自动检测 CPU 架构并下载 EasyTier 核心程序，支持 Padavan 和 OpenWrt 路由器系统
# 特性：
#   - 全自动下载 easytier-core 和 easytier-cli 二进制文件
#   - 支持多种 CPU 架构（arm/armv7/aarch64/x86_64/i686/mips/mipsel）
#   - 自动配置 iptables/nftables 防火墙规则实现 NAT 转发
#   - 支持命令行参数启动和配置文件启动两种方式
#   - 默认使用官方公共服务器 tcp://public.easytier.top:11010
#   - 兼容 EasyTier v2 版本，不兼容 v1 版本
#   - 支持自定义虚拟网卡名称（--dev-name 参数）
#   - 自动安装 OpenWrt 所需的 kmod-tun 内核模块
#   - 提供启动、停止、重启等控制功能
# 使用方法：
#   ./easytier2.sh -i <虚拟IP> -n <本地网段/24> --network-name <VPN名称> --network-secret <VPN密码>
#   ./easytier2.sh 0          # 停止 EasyTier
#   ./easytier2.sh 1/start    # 重启 EasyTier
# 注意事项：
#   - 需要 root 权限运行
#   - 确保设备有互联网连接以下载程序
#   - 虚拟网卡默认名称为 easytier2-tun0



export PATH='/tmp:/tmp/easytier:/etc/storage/bin:/tmp/script:/etc/storage:/opt/usr/sbin:/opt/usr/bin:/opt/sbin:/opt/bin:/usr/local/sbin:/usr/sbin:/usr/bin:/sbin:/bin:/media/mtd_rwfs/easytier:/media/mtd_rwfs/bin:/mnt/mmcblk0p27/easytier:/mnt/mmcblk0p27/bin'

# parameter=" -i <虚拟ip> -n <本地网段/24> --network-name <vpn名称> --network-secret <vpn密码> -p tcp://public.easytier.top:11010"



echo="/bin/echo -e"

parameter="$@"

log_ () {
local loge=$1
logger -t "【运行easytier脚本】" "${loge}"
$echo "\033[36;1m【$(TZ=UTC-8 date -R +%Y年%m月%d月\ %X)】 : \033[0m\033[35;1m$1 \033[0m"
# logger  "${loge}"
}

log_2 () {
local loge=$1
logger -t "【运行easytier脚本】" "${loge}"
$echo "\033[36;1m【$(TZ=UTC-8 date -R +%Y年%m月%d月\ %X)】 : \033[0m\033[32;1m$1 \033[0m"
# logger  "${loge}"
}



if [ -n "$(echo "${parameter}"|grep -- '--dev-name ')" ] ; then  # 判断参数上是有dev tun 名称，无则用easytier2-tun0作为tun名称
    DEV_NAME=`echo ${parameter}|awk -F '--dev-name ' '{print $2}'|awk  '{print $1}'`
    #DEV_NAME0="--dev-name ${DEV_NAME}"
    DEV_NAME0=""
else
    DEV_NAME="easytier2-tun0"
    DEV_NAME0=" --dev-name easytier2-tun0"
fi

if [ -n "$(echo "${parameter}"| grep -E "\-c |\-w ")" ] ; then DEV_NAME0="" ;fi


pidof_ () {

if [ -z "$(echo "${parameter}"| grep -E "\-c |\-w ")" ] ; then

if [ -n "$(echo "${parameter}" | grep -- '--dev-name ')" ] ; then

  ps -axu >/dev/null 2>&1

  if [ "$?" = 0 ] ; then
    ps -axu | grep -- 'easytier-core' | grep -- "--dev-name $DEV_NAME" | grep -v 'easytier2.sh' |grep -v grep |awk '{print $2}'
  else
    ps -w | grep -- 'easytier-core' | grep -- "--dev-name $DEV_NAME" | grep -v 'easytier2.sh' |grep -v grep |awk '{print $1}'
  fi

else

  ps -axu >/dev/null 2>&1

  if [ "$?" = 0 ] ; then
    ps -axu | grep -- 'easytier-core' | grep -- "--dev-name easytier2-tun0" | grep -v 'easytier2.sh' |grep -v grep |awk '{print $2}'
  else
    ps -w | grep -- 'easytier-core' | grep -- "--dev-name easytier2-tun0" | grep -v 'easytier2.sh' |grep -v grep |awk '{print $1}'
  fi

fi
else
if [ -n "$(which pgrep)" ];then pgrep easytier-core;else pidof easytier-core;fi
fi

}

pid=$(pidof_)

# if [ -f "/etc/storage/started_script.sh" ] ; then
#     [ -n "`ps |grep 'crond'|grep '\-d10'|grep -v grep|awk '{print $1}'`" ] || (killall crond && /usr/sbin/crond -d10)
# fi



if [ -z "${parameter}" ] ; then # 无参数时，提示用户输入参数
    log_ "去除#号可运行"
    log_ "输入运行参数-i <虚拟ip> -n <本地网段/24> --network-name <vpn名称> --network-secret <vpn密码> "
    [ -n "${pid}" ] && kill "${pid}"
    exit 0
fi

# easytier-core.sh 上无参数，退出运行

if [ "$1" = "0" ] ; then # 停止 EasyTier

    [ -n "${pid}" ] && kill "${pid}"
    [ -n "${pid}" ] && log_ "杀掉${pid}进程"

    exit 0
fi

if ( [ $1 = 1 ] || [ $1 = "start" ] ) ; then

user=`id -un` &>/dev/null
[ -z "$user" ] && user=`whoami`

if [ -f "/etc/storage/started_script.sh" ] ; then # 判断系统是否为padavan
    boot_up="/etc/storage/started_script.sh"
    cron="/etc/storage/cron/crontabs/${user}"
    easytier2_sh="/etc/storage/easytier2.sh"

else # 其他的系统
    boot_up="/etc/rc.local"
    cron="/etc/crontabs/${user}"
    easytier2_sh="/etc/easytier2.sh"
fi

parameter0="$(cat "${cron}" | grep "easytier2.sh" | grep -vE "^#" |grep -v "easytier2.sh\ 0" | awk -F 'easytier2\.sh' '{print $2}' | awk -F '\#' '{print $1}' | awk -F '\)' '{print $1}')"
[ -z "$parameter" ] && parameter0="$(cat "${boot_up}" | grep "easytier2.sh" |grep -v "easytier2.sh\ 0" | awk -F 'easytier2\.sh' '{print $2}' | awk -F '\#' '{print $1}' | awk -F '\)' '{print $1}'| awk -F '\&' '{print $1}')"

log_ "启动参数是：${parameter0}"

[ -n "$(pidof easytier-core)" ] && killall easytier-core && sh ${easytier2_sh} ${parameter0}

[ -z "$(pidof easytier-core)" ] && sh ${easytier2_sh} ${parameter0}

exit 0

fi

iptables_ () { # 配置 iptables/nftables 防火墙规则实现 NAT 转发

if [ -n "${pid}" ] ; then
#    DEV_NAME=$(echo "${parameter}"|awk -F '--dev-name ' '{print $2}'|awk  '{print $1}')
    # 命令行启动方式，参数传递提取虚拟网卡名称
    [ -z "${DEV_NAME}" ] && DEV_NAME=$(cat /tmp/easytier.log|grep -- 'tun device ready' | tail -n 1 | awk -F 'dev: ' '{print $2}')
    # web配置启动方式，从日志文件中提取虚拟网卡名称。
    [ -z "${DEV_NAME}" ] &&  DEV_NAME=$(cat /tmp/easytier.log|grep -- 'dev_name' | tail -n 1 | awk -F '"' '{print $2}')
    # 配置文件启动方式
    [ -z "${DEV_NAME}" ] &&  DEV_NAME='tun0'
    # 默认虚拟网卡名称tun0

    [ -z "`sysctl net.ipv4.ip_forward | grep 'net.ipv4.ip_forward = 1'`" ] && sysctl -w net.ipv4.ip_forward=1
    [ -z "`sysctl net.ipv6.conf.all.forwarding | grep 'net.ipv6.conf.all.forwarding = 1'`" ] && sysctl -w net.ipv6.conf.all.forwarding=1
    
    ip_segment=""
    # for i in $(seq 1 5);do ip_segment=$(ip route | grep  "dev.*${DEV_NAME}.* proto.*kernel " | awk '{print $1}');[ -n "${ip_segment}" ] && break;sleep 1 ;done
    ip_segment=$(ip route | awk -v DEV_NAME="$DEV_NAME" '$0 ~ "dev.*" DEV_NAME ".* proto.*kernel"  {print $1;exit}')    # 提取虚拟网卡的IP段
    # easytier-core启动后，用netstat查看对应的端口
    ports="$(netstat -tnplu | grep -v grep| grep  'easytier-core'|grep -- ':::')"  # 提取easytier-core的监听端口
    # easytier-core启动后，用netstat查看对应的端口
    # ports_tcp="$(echo "${ports}"|grep 'tcp'|awk  '{print $4}'|grep -oE '[0-9]*')"
    ports_tcp="$(echo "${ports}"|awk  '$0 ~ "tcp" {print $1}'| grep -oE '[0-9]*')"
    # easytier-core的TCP监听端口
    # ports_udp="$(echo "${ports}"|grep 'udp'|awk  '{print $4}'|grep -oE '[0-9]*')"
    ports_udp="$(echo "${ports}"|awk  '$0 ~ "udp" {print $1}'| grep -oE '[0-9]*')"
    # easytier-core的UDP监听端口
    if [ -f "`which nft`" ] ; then
    
        nft list table inet easytier_table >/dev/null 2>&1 || nft add table inet easytier_table
        nft list chain inet easytier_table forward >/dev/null 2>&1 || nft add chain inet easytier_table forward { type filter hook forward priority 0\; }
        nft list chain inet easytier_table input >/dev/null 2>&1 || nft add chain inet easytier_table input { type filter hook input priority filter \; policy accept \; }
        nft list chain inet easytier_table postrouting >/dev/null 2>&1 || nft add chain inet easytier_table postrouting { type nat hook postrouting priority 100 \; }
        
        
        nft list chain inet easytier_table forward | grep -sq "$DEV_NAME" || {
            nft insert rule inet easytier_table forward iifname $DEV_NAME accept
            nft insert rule inet easytier_table forward oifname $DEV_NAME accept
            nft insert rule inet easytier_table input iifname $DEV_NAME accept
            nft insert rule inet easytier_table postrouting  oifname $DEV_NAME counter masquerade
        }
        
        if [ -n "$ip_segment" ] ; then
            nft list chain inet easytier_table postrouting | grep -sq "$ip_segment" || nft insert rule inet easytier_table postrouting ip saddr $ip_segment counter masquerade
        fi
        
        for port_tcp in ${ports_tcp};do
        nft list chain inet easytier_table input |grep 'tcp' | grep -sq "${port_tcp}" || nft insert rule inet easytier_table input tcp dport ${port_tcp} accept
        done

        for port_udp in ${ports_udp};do
        nft list chain inet easytier_table input |grep 'udp' | grep -sq "${port_udp}" || nft insert rule inet easytier_table input udp dport ${port_udp} accept
        done
        
        # 查看全部规则用 nft list ruleset
        # 删除全部规则用 nft flush ruleset
        # 查看easytier_table表用 nft list table inet easytier_table
        # 删除整个easytier_table表用 nft delete table inet easytier_table
        # 删除easytier_table表中的input链用 nft delete chain inet easytier_table input

        
    else
    
        iptables -t nat -S POSTROUTING | grep -sq  "$DEV_NAME" || iptables -t nat -I POSTROUTING -o "$DEV_NAME" -j MASQUERADE
        iptables -S INPUT | grep -sq "$DEV_NAME" ||iptables -I INPUT -i "$DEV_NAME" -j ACCEPT
        iptables -S FORWARD | grep -sq "$DEV_NAME" || {
            iptables -I FORWARD -i "$DEV_NAME" -j ACCEPT
            iptables -I FORWARD -o "$DEV_NAME" -j ACCEPT
        }
        if [ -n "$ip_segment" ] ; then
            iptables -t nat -C POSTROUTING ! -o "$DEV_NAME" -s ${ip_segment} -j MASQUERADE  >/dev/null 2>&1 || iptables -t nat -I POSTROUTING -o "$DEV_NAME" -s ${ip_segment} -j MASQUERADE
        fi
        for port_tcp in ${ports_tcp};do
            iptables -C INPUT -p tcp --dport ${port_tcp} -j ACCEPT >/dev/null 2>&1 || iptables -I INPUT -p tcp --dport ${port_tcp} -j ACCEPT
            ip6tables -C INPUT -p tcp --dport ${port_tcp} -j ACCEPT >/dev/null 2>&1 || ip6tables -I INPUT -p tcp --dport ${port_tcp} -j ACCEPT
        done

        for port_udp in ${ports_udp};do
            iptables -C INPUT -p udp --dport ${port_udp} -j ACCEPT >/dev/null 2>&1 || iptables -I INPUT -p udp --dport ${port_udp} -j ACCEPT
            ip6tables -C INPUT -p udp --dport ${port_udp} -j ACCEPT >/dev/null 2>&1 || ip6tables -I INPUT -p udp --dport ${port_udp} -j ACCEPT
        done

    fi

fi


}

iptables_



if [ -z "$(echo "${parameter}"|grep -- '-p ')" ] ; then

PEERS="tcp://public.easytier.top:11010"

if [ -z "$(echo "${parameter}"| grep -E "\-c |\-w ")" ] ; then

PEERS="\-p ${PEERS}"
else
PEERS=""
fi

fi






[ -f "/tmp/easytier_${DEV_NAME}_tmp" ] && easytier_tmp2=$(head -n 1 "/tmp/easytier_${DEV_NAME}_tmp") || easytier_tmp2="::"
( [ "${parameter}" = "${easytier_tmp2}" ] && [ ! -z "$(pidof_)" ] ) && {
exit 0
}
##参数相同并在运行中，退出运行

echo "${parameter}" > "/tmp/easytier_${DEV_NAME}_tmp"
##将参数记录到临时文件中

SCRIPT_DIR="$(cd $(dirname $0); pwd)"
# echo "脚本所在目录: $SCRIPT_DIR"

if [ -f "${SCRIPT_DIR}/easytier-core" ]  ; then
    easytier="${SCRIPT_DIR}/easytier-core"
elif  [ -n "which easytier-core" ] ; then
    easytier=$(which easytier-core)
elif [ -f "/tmp/easytier-core" ] ; then  
    easytier="/tmp/easytier-core"
elif [ -f "/etc/storage/easytier-core" ] ; then
    easytier="/etc/storage/easytier-core"
elif [ -f "/etc/storage/bin/easytier-core" ] ; then
    easytier="/etc/storage/bin/easytier-core"
elif [ -f "/etc/easytier-core" ] ; then
    easytier="/etc/easytier-core"
elif [ -f "/usr/bin/easytier-core" ] ; then
    easytier="/usr/bin/easytier-core"
elif [ -f "/jffs/easytier-core" ] ; then
    easytier="/jffs/easytier-core"
else
    easytier=""
    ##上述目录都不存在easytier-core
fi
## 查找easytier文件
[ -f "${easytier}" ] && [ -x "${easytier}" ] && chmod +x "${easytier}"



if [ "${easytier}" = "" ] ; then

cpucore_ () {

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

if ([ "$cpucore" = "armv7" ] || [ "$cpucore" = "arm" ]); then
  if cat /proc/cpuinfo | grep Features | grep -i 'half' >/dev/null 2>&1; then
    cpucore=${cpucore}hf
    hf=hf
  fi
fi

}

easytier="/tmp/easytier-core"

unzip_ () {

        if [ -n "$(which unzip)" ] ; then
            unzip="$(which unzip)"
        else
            [ ! -f "/tmp/unzip" ] && {
            curl -o "/tmp/unzip" -kf --connect-timeout 10 --retry 3 https://183.66.27.14:50000/unzip/unzip_${cpucore}
            [ $? = 0 ] || curl -o "/tmp/unzip" --connect-timeout 10 --retry 3 http://w.liaoh.cloudns.be/other/unzip_${cpucore}
            [ $? = 0 ] || curl -o "/tmp/unzip" --connect-timeout 10 --retry 3 http://w.443445.xyz/other/unzip_${cpucore}
            chmod +x "/tmp/unzip"
            }
            /tmp/unzip -h &>/dev/null
            if [ $? = 0 ] ; then
                echo 'unzip解压命令下载成功' 
            else
                echo '系统无解压unzip命令,请手动安装'
                rm -rf /tmp/unzip
                exit 1
            fi

            unzip="/tmp/unzip"
        fi
    }

 

github_download_unzip_ () { # 从githup下载


tmp_dir="/tmp/easytier.zip"
# 自定义路径
user="EasyTier"
repositories="EasyTier"
tag_tmp="v2.3.2"
soft_name="easytier"

GH_PROXYS="
https://ghproxy.net/
https://github.moeyy.xyz/
https://ghfile.geekertao.top/
https://mirror.ghproxy.com/
"
# 多个加速节点

tag="$( curl -#k --connect-timeout 3 --user-agent "user_agent" https://api.github.com/repos/$user/$repositories/releases/latest  | awk -F 'html_url' '{print $2}' | awk -F '/' '{print $8}' | awk -F '"' '{print $1}'|head -n 1)"
[ -z "$tag" ] && tag="$( curl -#ksL --connect-timeout 3 --user-agent "user_agent"  https://api.github.com/repos/$user/$repositories/releases/latest | awk -F 'html_url' '{print $2}' | awk -F '/' '{print $8}' | awk -F '"' '{print $1}' |head -n 1 )"
[ -z "$tag" ] && tag="${tag_tmp}"

url="https://github.com/${user}/${repositories}/releases/download/${tag}/${soft_name}-linux-${cpucore}-${tag}.zip"

for GH_PROXY in ${GH_PROXYS}
do

    curl -#ko "${tmp_dir}" "${GH_PROXY}${url}"  >/dev/null 2>&1
    
if	[ "$?" = 0 ] ; then
    [ -f "${tmp_dir}" ] && log_ "下载成功！"
    
    
    
    $unzip -o "${tmp_dir}" -d /tmp/
    mv /tmp/easytier-linux-${cpucore}/easytier-core /tmp/easytier-core
    mv /tmp/easytier-linux-${cpucore}/easytier-cli /tmp/easytier-cli
 chmod +x /tmp/easytier-core /tmp/easytier-cli
if [ $(($(${easytier-core} -h | wc -l))) -gt 3 ] ; then
            log_ "程序与系统匹配！"
    [ -f "${tmp_dir}" ] && rm -f "${tmp_dir}"
   log_ "从$k下载的与设备匹配"
      break
  else
      log_ "程序与系统不匹配！"
            [ -f "/tmp/easytier-core" ] && rm "/tmp/easytier-core"  && log_ "正在删除！" 
            [ -f "/tmp/easytier-cli" ] && rm "/tmp/easytier-cli"  && log_ "正在删除！" 
            sleep 2 
            echo -e "\n\n"
            log_ "准备下一个地址下载..."
    fi

fi
done
log_ "从$k下载的与设备匹配"
[ -f "${tmp_dir}" ] && rm -f "${tmp_dir}"

}

github_download_tar_ () { # 从githup下载


tmp_dir="/tmp/easytier.tar.gz"
# 自定义路径
user="lmq8267"
repositories="EasyTier"
tag_tmp="v2.2.1"
soft_name="easytier"

GH_PROXYS="https://ghfast.top/
https://gh.ddlc.top/
https://gh.llkk.cc/
https://github.moeyy.xyz/
https://mirror.ghproxy.com/
https://ghproxy.net/"
# 多个加速节点

tag="$( curl -#k --connect-timeout 3 --user-agent "user_agent" https://api.github.com/repos/$user/$repositories/releases/latest  | awk -F 'html_url' '{print $2}' | awk -F '/' '{print $8}' | awk -F '"' '{print $1}'|head -n 1)"
[ -z "$tag" ] && tag="$( curl -#ksL --connect-timeout 3 --user-agent "user_agent"  https://api.github.com/repos/$user/$repositories/releases/latest | awk -F 'html_url' '{print $2}' | awk -F '/' '{print $8}' | awk -F '"' '{print $1}' |head -n 1 )"
[ -z "$tag" ] && tag="${tag_tmp}"


case "${cpucore}" in 
    "mipsel") url="https://github.com/${user}/${repositories}/releases/download/${tag}/${soft_name}-mipsel-linux-muslsf.tar.gz"
    ;;
    "mips")  url="https://github.com/${user}/${repositories}/releases/download/${tag}/${soft_name}-mips-linux-muslsf.tar.gz"
    ;;
    "x86_64")  url="https://github.com/${user}/${repositories}/releases/download/${tag}/${soft_name}-x86_64-linux-musl.tar.gz"
    ;;
    "i686") url="https://github.com/${user}/${repositories}/releases/download/${tag}/${soft_name}-i686-linux-musl.tar.gz"
    ;;
    "arm")  url="https://github.com/${user}/${repositories}/releases/download/${tag}/${soft_name}-arm-linux-musleabi${hf}.tar.gz"
    ;;
    "armv7")  url="https://github.com/${user}/${repositories}/releases/download/${tag}/${soft_name}-armv7-linux-musleabi${hf}.tar.gz"
    ;;
    "aarch64")  url="https://github.com/${user}/${repositories}/releases/download/${tag}/${soft_name}-aarch64-linux-musl.tar.gz"
    ;;
esac


# url="https://github.com/${user}/${repositories}/releases/download/${tag}/${soft_name}-${cpucore}-linux-musleabi.tar.gz"


for GH_PROXY in ${GH_PROXYS}
do

    curl -#ko "${tmp_dir}" "${GH_PROXY}${url}"  >/dev/null 2>&1
    
if	[ "$?" = 0 ] ; then
    [ -f "${tmp_dir}" ] && log_ "下载成功！"
    tar -zxvf ${tmp_dir} -C /tmp easytier-core easytier-cli
#    mv /tmp/easytier-linux-${cpucore}/easytier-core /tmp/easytier-core
#    mv /tmp/easytier-linux-${cpucore}/easytier-cli /tmp/easytier-cli
 chmod +x /tmp/easytier-core /tmp/easytier-cli
if [ $(($(${easytier-core} -h | wc -l))) -gt 3 ] ; then
            log_ "程序与系统匹配！"
    [ -f "${tmp_dir}" ] && rm -f "${tmp_dir}"
   log_ "从$k下载的与设备匹配"
      break
  else
      log_ "程序与系统不匹配！"
            [ -f "/tmp/easytier-core" ] && rm "/tmp/easytier-core"  && log_ "正在删除！" 
            [ -f "/tmp/easytier-cli" ] && rm "/tmp/easytier-cli"  && log_ "正在删除！" 
            sleep 2 
            echo -e "\n\n"
            log_ "准备下一个地址下载..."
    fi

fi
done
log_ "从$k下载的与设备匹配"
[ -f "${tmp_dir}" ] && rm -f "${tmp_dir}"

}


cpucore_
unzip_
github_download_unzip_


[ -f "/tmp/easytier-core" ] && easytier="/tmp/easytier-core" || exit 1
fi


test ! -z "`uname -a | tr [A-Z] [a-z]|grep -o wrt`" &&  test -z "`opkg list-installed|grep kmod-tun`" && opkg update && opkg install kmod-tun
## 判断openwrt有无安装tun模块，无就进行安装
test ! -x "${easytier}" && chmod +x "${easytier}"
## 判断文件有无执行权限，无赋予运行权限



[ -n "${pid}" ] && kill -9 "${pid}"
## 先退出旧运行参数的进程

nohup=$(which nohup)

#new_parameter=$(echo $parameter | sed 's/-p [^ ]*//g')



$echo "$(date +%s)" > /tmp/easytier.log # 截取当时运行时间

$echo "$parameter" >> /tmp/easytier.log # 脚本运行参数

${nohup} ${easytier} ${DEV_NAME0} ${parameter} ${PEERS}  --console-log-level off >>/tmp/easytier.log 2>&1 &
# 这是个脚本的核心


log_ "等待3秒启动..."
for i in 3 2 1; do
    log_ "$i"
    sleep 1
done

cat /tmp/easytier.log
## 截取当时运行时间
pid=$(pidof_)

iptables_


if [ -z "${pid}" ] ; then
log_ "运行失败"

else

log_2 "${easytier} ${DEV_NAME0} ${parameter} ${PEERS} 运行成功"

fi


