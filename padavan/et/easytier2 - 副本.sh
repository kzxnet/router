#!/bin/sh

# 脚本适合于 padavan 和 openwrt 运行
# 脚本全自动为下载easytier-core和easytier-cli
# 脚本只适合于easytier v2,不兼容easytier v1
# 脚本默认使用官方公共服务器，不写-e 参数直接使用官方公共服务器
# 脚本支持txt记录解析 -p txt:域名
# 脚本支持短链接重定向 -p 短链接
# 脚本支持ip4p记录解析 -p ip4p:域名




# parameter=" -i <虚拟ip> -n <本地网段/24> --network-name <vpn名称> --network-secret <vpn密码> -e tcp://public.easytier.top:11010"

parameter="$@"

log_ () {
local loge=$1
logger -t "【运行easytier脚本】" "${loge}"
echo -e "\033[36;1m【$(TZ=UTC-8 date -R +%Y年%m月%d月\ %X)】 : \033[0m\033[35;1m$1 \033[0m"
# logger  "${loge}"
}

log_2 () {
local loge=$1
logger -t "【运行easytier脚本】" "${loge}"
echo -e "\033[36;1m【$(TZ=UTC-8 date -R +%Y年%m月%d月\ %X)】 : \033[0m\033[32;1m$1 \033[0m"
# logger  "${loge}"
}

[ -n "$(echo "${parameter}"|grep '\--dev-name ')" ] && { # 判断参数上是有dev tun 名称，无则用easytier2-tun0作为tun名称
DEV_NAME=`echo ${parameter}|awk -F '--dev-name ' '{print $2}'|awk  '{print $1}'`
#DEV_NAME0="--dev-name ${DEV_NAME}"
DEV_NAME0=""
} || {
DEV_NAME="easytier2-tun0"
DEV_NAME0=" --dev-name easytier2-tun0"
}


pidof_ (){

[ -n "$(echo "${parameter}"|grep ' --dev-name ')" ] && {
ps -w | grep easytier-core | grep " --dev-name ${DEV_NAME}" | grep -v "easytier-core\.sh" |grep -v grep |awk '{print $1}'
} || {
ps -w | grep easytier-core | grep " --dev-name easytier2-tun0" | grep -v "easytier-core\.sh" |grep -v grep |awk '{print $1}'
}

}

[ -f "/etc/storage/started_script.sh" ] && {
[ -n "`ps |grep 'crond'|grep '\-d10'|grep -v grep|awk '{print $1}'`" ] || (killall crond && /usr/sbin/crond -d10)
}



[ -z "${parameter}" ] && {
log_ "去除#号可运行"
log_ "输入运行参数-i <虚拟ip> -n <本地网段/24> --network-name <vpn名称> --network-secret <vpn密码> "
[ -n "$(pidof_)" ] && kill "$(pidof_)"
exit 0
}

# easytier-core.sh 上无参数，退出运行

[ "$1" = "0" ] && {

[ -n "$(pidof_)" ] && kill "$(pidof_)"
[ -n "$(pidof_)" ] && log_ "杀掉$(pidof_)进程"

exit 0
}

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

iptables_ () {



if [ -n "`pidof easytier-core`" ] ; then

iptables_save="$(iptables-save)"

[ -z "$(echo "iptables_save" | grep -- "-A INPUT -i ${DEV_NAME} -j ACCEPT")" ] && iptables -I INPUT -i ${DEV_NAME} -j ACCEPT 

iptables -C INPUT -i ${DEV_NAME} -j ACCEPT &>/dev/null || iptables -I INPUT -i ${DEV_NAME} -j ACCEPT # 开放自身的

if [ -n "$(echo "${parameter}"|grep '\-n ')" ] ; then

    test -z "`sysctl net.ipv4.ip_forward | grep 'net.ipv4.ip_forward = 1'`" && sysctl -w net.ipv4.ip_forward=1 && log_ "开启系统内核转发功能"  
# 检查是否开启了内核转发，允许外部网络中的计算机(手机、电脑、平板、监控等等)通过padavan等访问路由下的内部设备（也包含没有网关指向padavan的内部设备）

LOCAL_NETWORK="$(echo "${parameter}"|awk -F '-n ' '{print $2}'| awk '{print $1}')"


[ -z "$(echo "iptables_save" | grep -- "-A FORWARD -i ${DEV_NAME} -j ACCEPT")" ] && iptables -I FORWARD -i ${LOCAL_NETWORK} -j ACCEPT
[ -z "$(echo "iptables_save" | grep -- "-A FORWARD -o ${DEV_NAME} -j ACCEPT")" ] && iptables -I FORWARD -o ${LOCAL_NETWORK} -j ACCEPT


iptables -C FORWARD -o ${LOCAL_NETWORK} -j ACCEPT || iptables -I FORWARD -o ${LOCAL_NETWORK} -j ACCEPT
iptables -C FORWARD -i ${LOCAL_NETWORK} -j ACCEPT || iptables -I FORWARD -i ${LOCAL_NETWORK} -j ACCEPT

fi
fi

}

iptables_

natmap_addr="/tmp/natmap_easytier_${DEV_NAME}_addr.txt"
# 自定义natmap_addr的路径

if [  -n "$(echo "${parameter}"|grep ' -e ')" ] ; then

:<< '!'
if [ -n "$(echo "${parameter}"|grep ' -e ' |grep -o '\://')" ] ; then

PEERS=$(echo "${parameter}"|grep ' -e ' |awk -F ' -e ' '{print $2}' | awk '{print $1}')

elif [ -n "$(echo "${parameter}"|grep ' -e ' |grep -o ' txt:')" ] ; then
ddns=$(echo "${parameter}"|grep ' -e '|awk -F 'txt:' '{print $2}' | awk '{print $1}')
ip_port=$(curl -k -s "https://ipw.cn/api/dns/${ddns}/TXT/all" |  grep -oE '"Type":"TXT","recordValue":[^,}]*' | grep -oE '[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+:[0-9]+' | head -n 1 )
if  echo "$ip_port" | grep -E '^([0-9]{1,3}\.){3}[0-9]{1,3}:[0-9]{1,5}$' &>/dev/null 2>&1 ; then
PEERS=$(echo " udp://${ip_port}")
else
log_ "txp:$ddns公共地址有误"
exit 1
fi

elif [ -n "$(echo "${parameter}"|grep ' -e ' |grep -o ' ip4p:')" ] ;then
ddns=$(echo "${parameter}"|grep ' -e '|awk -F ' ip4p:' '{print $2}' | awk '{print $1}')
ip4p_addr=$(curl -k -s "https://ipw.cn/api/dns/${ddns}/AAAA/all" | grep -o -i  "2001::[0-9a-fA-F:]\+" | head -n 1 )

[ ! -z "$(echo "$ip4p_addr" | grep -o -i  "2001::[0-9a-fA-F:]\+")" ] && {
            eval $(echo "$addr" | awk '/2001/'|cut -d ':' -f 1-6 | awk -F ':' '{print "port="$3" ipa="$4" ipb="$5 }')
            port=$((0x$port))
            ip1=$((0x${ipa:0:2}))
            ip2=$((0x${ipa:2:2}))
            ip3=$((0x${ipb:0:2}))
            ip4=$((0x${ipb:2:2}))
            ip_port="${ip1}.${ip2}.${ip3}.${ip4}:${port}"
            } || {
            log_ "ip4p:$ddns公共地址有误"
            exit 1
            }
PEERS=$(echo "udp://${ip_port}")

else

shorturl=$(echo "${parameter}"|awk -F ' -e' '{print $2}' | awk '{print $1}')
ip_port=`curl $shorturl`
[ -z "$ip_port" ] && ip_port=`curl -i $shorturl | grep -oE '[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+:[0-9]+|[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+' |head -n 1`

PEERS=$(echo "udp://${ip_port}")

fi

!
echo ""

else

PEERS="tcp://public.easytier.top:11010"

fi

echo "$(date "+%G-%m-%d %H:%M:%S") easytier公共节点ip更新记录: $PEERS" >> "${natmap_addr}"





[ -f "/tmp/easytier_${DEV_NAME}_tmp" ] && easytier_tmp2=$(head -n 1 "/tmp/easytier_${DEV_NAME}_tmp") || easytier_tmp2="::"
( [ "${parameter}" = "${easytier_tmp2}" ] && [ ! -z "$(pidof_)" ] ) && {
exit 0
}
##参数相同并在运行中，退出运行

echo "${parameter}" > "/tmp/easytier_${DEV_NAME}_tmp"
##将参数记录到临时文件中

SCRIPT_DIR="$(cd $(dirname $0); pwd)"
# echo "脚本所在目录: $SCRIPT_DIR"


if [ -f "${SCRIPT_DIR}/easytier_set_dir.txt" ] && [ -f "$(tail -n 1 ${SCRIPT_DIR}/easytier_set_dir.txt)/easytier-core" ] ; then
    easytier="$(tail -n 1 ${SCRIPT_DIR}/easytier_set_dir.txt)/easytier-core"
elif [ -f "/tmp/easytier-core" ] ; then  
    easytier="/tmp/easytier-core"
elif [ -f "/etc/storage/easytier-core" ] ; then
    easytier="/etc/storage/easytier-core"
elif [ -f "/etc/storage/bin/easytier-core" ] ; then
    easytier="/etc/storage/bin/easytier-core"
elif [ -f "/etc/easytier-core" ] ; then
    easytier="/etc/easytier-core"
elif [ -f "/usr/bin/veasytier-core" ] ; then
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
			curl -o "/tmp/unzip" --connect-timeout 10 --retry 3 http://w.1hc.us.kg/other/unzip_${cpucore}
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
user="lmq8267"
repositories="EasyTier-Redir"
tag_tmp="v2.2.2"
soft_name="easytier"

GH_PROXYS="
https://gh.ddlc.top/
https://gh.llkk.cc/
https://github.moeyy.xyz/
https://mirror.ghproxy.com/
https://ghproxy.net/
"
# 多个加速节点

tag="$( curl -#k --connect-timeout 3 --user-agent "user_agent" https://api.github.com/repos/$user/$repositories/releases/latest  | awk -F 'html_url' '{print $2}' | awk -F '/' '{print $8}' | awk -F '"' '{print $1}'|head -n 1)"
[ -z "$tag" ] && tag="$( curl -#ksL --connect-timeout 3 --user-agent "user_agent"  https://api.github.com/repos/$user/$repositories/releases/latest | awk -F 'html_url' '{print $2}' | awk -F '/' '{print $8}' | awk -F '"' '{print $1}' |head -n 1 )"
[ -z "$tag" ] && tag="${tag_tmp}"

url="https://github.com/${user}/${repositories}/releases/download/${tag}/${soft_name}-linux-${cpucore}-${tag}.zip"

for GH_PROXY in ${GH_PROXYS}
do

    curl -#ko "${tmp_dir}" "${GH_PROXY}${url}"  &>/dev/null
    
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

GH_PROXYS="
https://ghfast.top/
https://gh.ddlc.top/
https://gh.llkk.cc/
https://github.moeyy.xyz/
https://mirror.ghproxy.com/
https://ghproxy.net/
"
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

    curl -#ko "${tmp_dir}" "${GH_PROXY}${url}"  &>/dev/null
    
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

:<<'!'

if [ -n "$(which unzip)" ] ; then
  github_download_unzip_
else
  log_ "当前系统无“unzip”命令"

  if [ -n "$(which tar)" ] ; then
    
  else
    log_ "当前系统也无“tar”命令,退出！"
    exit 1
  fi



fi

!

[ -f "/tmp/easytier-core" ] && easytier="/tmp/easytier-core" || exit 1
fi


test ! -z "`uname -a | tr [A-Z] [a-z]|grep -o wrt`" &&  test -z "`opkg list-installed|grep kmod-tun`" && opkg update && opkg install kmod-tun
## 判断openwrt有无安装tun模块，无就进行安装
test ! -x "${easytier}" && chmod +x "${easytier}"
## 判断文件有无执行权限，无赋予运行权限



[ -n "$(pidof_)" ] && kill -9 "$(pidof_)"
## 先退出旧运行参数的进程

nohup=$(which nohup)

new_parameter=$(echo $parameter | sed 's/-e [^ ]*//g')

log_ " ${easytier} ${DEV_NAME0} ${new_parameter} -e ${PEERS}"

${nohup} ${easytier} ${DEV_NAME0} ${new_parameter} -e ${PEERS}  >/tmp/easytier.txt 2>&1  &
# 这是个脚本的核心
sleep 2

cat /tmp/easytier.txt
## 截取当时运行时间

iptables_

[ -z "$(pidof_)" ] && log_ "运行失败" || log_2 "${easytier} ${DEV_NAME0} ${new_parameter} -e ${PEERS} 运行成功"

exit 0
