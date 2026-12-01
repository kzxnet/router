#!/bin/sh

##在ssh终端中运行 sh -c "$(curl -#k https://w.240200.xyz/easytier/et_i.sh)"

# 脚本消息：
# for easytier 交互式脚本
# 脚本制作人：liaohcai
# 脚本制作日期：2025-7-18
# 脚本更新日期：2026-5-23

# 脚本使用方法：
# 1. 在SSH终端中直接运行（在线安装）：
#    sh -c "$(curl -#k https://w.240200.xyz/easytier/et_i.sh)"
#
# 2. 或者下载到本地后运行：
#    chmod +x et_i.sh
#    ./et_i.sh
#
# 3. 脚本功能说明：
#    - 支持多种路由器系统（Padavan、梅林、小米路由等）
#    - 支持多种安装路径选择
#    - 提供交互式配置界面
#    - 支持命令行、配置文件、Web三种启动方式
#    - 自动配置开机自启
#    - 提供快捷命令别名
#
# 4. 常用快捷命令（安装后生效）：
#    - et 或 easytier：启动交互式管理界面
#
# 5. 主菜单功能：
#    【1】安装 - 选择安装目录并下载必要文件
#    【2】启动方式配置 - 配置命令行/配置文件/Web方式
#    【3】开机自启配置 - 设置开机自动启动
#    【4】运行 - 启动easytier服务
#    【5】查看链接情况 - 查看节点连接状态
#    【6】停止运行 - 停止easytier服务
#    【7】卸载 - 卸载easytier
#    【h】查看帮助
#    【l】查看日志文件
#    【0】退出脚本


# 脚本运行逻辑说明：
# 1. 脚本首先设置环境变量和路径
# 2. 检测当前系统类型（Padavan、梅林、小米路由等）并设置对应路径
# 3. 定义颜色变量和辅助函数
# 4. 主菜单循环显示，根据用户选择执行对应功能
# 5. 支持安装、配置、启动、停止、卸载等完整生命周期管理
# 6. 提供命令行、配置文件、Web三种启动方式配置
# 7. 支持开机自启配置和快捷命令别名设置

# 主程序入口 main_menu


export LANG=zh_CN
export PATH='/tmp:/etc/storage/bin:/etc/storage/bin:/tmp/script:/etc/storage:/opt/usr/sbin:/opt/usr/bin:/opt/sbin:/opt/bin:/usr/local/sbin:/usr/sbin:/usr/bin:/sbin:/bin:/media/mtd_rwfs/easytier:/mnt/mmcblk0p27/easytier'

echo="/bin/echo -e"



if [ -f "/etc/storage/started_script.sh" ] ; then
	user=`whoami`
	cron="/etc/storage/cron/crontabs/${user}"
	# easytier_sh="/etc/storage/easytier2.sh"
	# et_i_sh="/etc/storage/et_i.sh"
	start_up="/etc/storage/started_script.sh"
	profile="/etc/storage/profile.sh"

else
	user=`id -un`
	cron="/etc/crontabs/${user}"
	# easytier_sh="/etc/easytier2.sh"
	# et_i_sh="/etc/et_i.sh"
	start_up="/etc/rc.local"
	profile="/etc/profile.sh"
fi

#save_bin (){

#if [ -d "/jffs" ] ; then
#save_easytier="/jffs/easytier-core"
#save_easytier_cli="/jffs/easytier-cli"
#elif [ -f "/data/etc/crontabs/root" ] ; then
#save_easytier="/data/etc/easytier-core"
#save_easytier_cli="/data/etc/easytier-cli"
#elif [ -f "/etc/storage/started_script.sh" ] ; then
#save_easytier="/etc/storage/easytier-core"
#save_easytier_cli="/etc/storage/easytier-cli"
#else
#save_easytier="/usr/bin/easytier-core"
#save_easytier_cli="/usr/bin/easytier-cli"
#fi

#}

#save_bin


BLUE_COLOR='\033[0;34m'     # 蓝色
GREEN_COLOR='\033[0;32m'     # 绿色
PINK_COLOR='\033[0;35m'   # 紫色
RED_COLOR='\033[0;31m'     # 红色
ORANGE_COLOR='\033[38;5;208m'     # 橙色
GRAY_COLOR='\033[0;37m'     # 灰色
RES_COLOR='\033[0;0m'       # 重置颜色


tun_log_ () {
ps -x >/dev/null 2>&1

if [ "$?" = 0 ] ; then
	easytier_tun="$(ps -xua | grep -- 'easytier-core '|grep -v 'grep' | awk -F '-d ' '{print $2}' |awk '{print $1}')"
else
	easytier_tun="$(ps | grep -- 'easytier-core '|grep -v 'grep' | awk -F '-d ' '{print $2}' |awk '{print $1}')"
fi

if [ -z "${easytier_tun}" ] ; then easytier_log=$(find /tmp -name easytier_*.log);else easytier_log="/tmp/easytier_${easytier_tun}.log" ; fi
}



easytier_time () { # 获取运行时长

# easytier_log="/tmp/easytier_$TUN.log"
easytier_log="/tmp/easytier.log"


if [ -f "${easytier_log}" ] ; then 

start_time=$(head -n 1 "${easytier_log}" )
if [ -n "$start_time" ] ; then
time="$(( `date +%s` - ${start_time}))"
day=$((time/86400))
[ "$day" = "0" ] && day='' || day=" $day天"
time="`date -u -d @${time} +%H小时%M分%S秒`"
fi
$echo  "${BLUE_COLOR}现已运行:${GREEN_COLOR}${day}${time}${RES_COLOR}"

fi


}


easytier_list_ () {

if [ -n "$(pidof easytier-core)" ] ; then
$echo "系统中运行easytier-core进程信息:\n"

# $echo "$(pidof easytier-core |  awk -v RS=' '  '{print $1}')" |while IFS= read -r i; do
for i in $(pidof easytier-core) ; do
if ps aux >/dev/null 2>&1 ; then
COMMAND=$(ps aux |grep "$i" |grep -v 'grep' | awk -F '/easytier-core' '{print $2}')
else
COMMAND=$(cat /proc/${i}/cmdline | awk '{print $1}'| tr '\n' ' ')
fi
$echo "${BLUE_COLOR}进程名称：${GREEN_COLOR}${COMMAND}${RES_COLOR}"
$echo "${BLUE_COLOR}运存占用：${GREEN_COLOR}$(cat /proc/${i}/status | grep -w VmRSS | awk '{printf "%.1f MB", $2/1024}')${RES_COLOR}"

TUN="$(echo ${COMMAND}|awk -F '--dev-name ' '{print $2}' |awk '{print $1}')"

easytier_time
$echo
done
else
$echo "当前系统无easytier-core进程"
fi
$echo ""
}

usage () {
tun_log_

if [ -n "$(ps |grep -v grep  | grep 'easytier-core' | grep -- '-c ')" ] ; then
show='配置文件方式'
elif [ -n "$(ps | grep -v grep  | grep 'easytier-core' | grep -- '-w ')" ] ; then
show='web配置方式'
elif [ -n "$(ps | grep -v grep  | grep 'easytier-core')" ]; then
show='命令行方式'
else
show='无运行'
fi

$echo "

\033[7;31m欢迎使用EASYTIER${RES_COLOR}
\033[6;31m=====================${RES_COLOR}

"
easytier_list_
$echo "

$([ -z "$(grep 'ET安装目录' "$start_up")" ] && echo "【 1 】${RED_COLOR}未安装${RES_COLOR}" || echo "${GREEN_COLOR}【 1 】已安装")

【 2 】启动方式参数配置、运行($show)

【 3 】开机自启配置

【 4 】运行

【 5 】查看链接情况

【 6 】停止运行

【 7 】卸载

【 h 】查看帮助

【 l 】查看日志文件


【 0 】退出（请勿用ctrl+C中断，否则进程会被强制终止）${RES_COLOR}

"|sed 's/【/'$($echo "${ORANGE_COLOR}【")'/g;s/】/'$($echo "】${GREEN_COLOR}")'/g;'

} 


dir_avail(){ # 检查目录是否可用
	local dir=$1
	local type=$2
	df $type $dir |awk '{ for(i=1;i<=NF;i++){ if(NR==1){ arr[i]=$i; }else{ arr[i]=arr[i]" "$i; } } } END{ for(i=1;i<=NF;i++){ print arr[i]; } }' |grep -E 'Ava|可用' |awk '{print $2}'
}



main_menu () { # 主菜单
while true; do
clear
usage
read -n 1 -p  "请输入对应数字（ 0 退出 ） ： " install
case "${install}" in 
	"1") [ -n "$(grep -- 'ET安装目录' "$start_up")" ] && continue 
		 usage_1 ;;
	"2") usage_2 ;;
	"3") usage_3 ;;
	"4") usage_4 ;;
	"5") usage_5 ;;
	"6") usage_6 ;;
	"7") usage_7 ;; # 卸载
	"h") usage_h ;;
	"l" )
	
	for j in ${easytier_log};do # 查看日志
	cat $j
	echo '---------------------'
	done
	read -n 1 
	;;
	"0") exit 0
	;;


 esac
# read -n 1 # 暂停
done
}

script_download_ (){ # 下载脚本
$echo "开始更新最新的脚本"
local script="$1"
# 脚本名称

urls="
https://w.240200.xyz/easytier/${script}
https://w.443445.xyz/easytier/${script}
http://s4.serv00.com:19213/easytier/${script}"

# 尝试下载并检查每个URL
# http://liaoh.web3v.vip/${script}

for url in ${urls} ;do
    $echo "尝试下载: $url"
    
    # 使用curl下载文件
    retry='--retry 3 --retry-delay 2 --retry-max-time 10'
    if curl $retry -#fko "/tmp/${script}" "$url" ; then
        $echo "下载成功: $url"
         [ -x "/tmp/${script}" ] || chmod +x "/tmp/${script}"
        # 检查文件的第一行是否包含 #! 字符串
        if head -n 1 /tmp/${script} | grep -q '^#!'; then
         [ -x "/tmp/${script}" ] || chmod +x "/tmp/${script}"
            $echo "文件检查通过，是shell脚本"
            break  # 成功下载并验证后退出循环
        else
            rm -f "/tmp/${script}_tmp" && $echo "删除${script}_tmp成功"
            $echo "文件不是shell脚本，尝试下一个地址"
        fi
    else
        $echo "下载失败: $url，尝试下一个地址"
    fi
done

}

DIR_ (){
local dir=$(echo $1|tr -d \')
while true ; do

[ -z "${dir}" ] && dir=$dir
[ -z "${dir}" ] && dir='/'

DIRS=$(find ${dir} -mindepth 1 -maxdepth 1 -type d)

j=0
clear
echo
echo
echo "=== 交互式目录选择 ==="
for i in $DIRS ; do
j=$(($j+1))
#echo "【 $j 】$(du -h -s $i)"
echo "【 $j 】$i"

done

echo "----------------------"
dir_avail "$dir" -h
echo
echo '【 0 】 返回上一级目录'
echo '【 c 】 自定义目录'
echo '【 ↵ 】 确认该('$dir')目录并退出'
read -p '请选择目录对应的【序号】:' choice
case $choice in
"")
dir=$dir
break
;;
	0 ) dir=$(echo "${dir%/*}")
;;
c|C ) read -p '请输入自定义目录' dir
break
;;
	*[!0-9]* )
echo "错误：请输入数字或q" # >&2
read re
;;
	* )
if [ "$choice" -ge 1 ] && [ "$choice" -le "$j" ]; then
#		dir=$(echo "$DIRS"|sed -n "${choice}p" )
dir=$(echo "$DIRS"|awk 'NR=='"${choice}"'{printf $0}')
echo $dir
else
echo "错误：请输入 0-$j 之间的数字"
read re
fi
;;
esac
done
di=$dir
}

profile_ (){ # 添加快捷方式
local script_path=$1
local script_name=$(basename $script_path)
local alias1=$2
local alias2=$3

if [ -f "/etc/storage/started_script.sh" ] ; then 
# 判断是为padavan系统,因为该系统的/etc目录是不可写入的，所以需要使用/etc/storage目录，来添加快捷方式

	if [ -z "`cat /etc/profile | grep -- "$script_name"`" ] ; then
		[ -f /etc/storage/profile ] || cp /etc/profile /etc/storage/profile
		sed -i "/$script_name/d" /etc/storage/profile
		$echo 'alias '$alias1'="sh '${script_path}"'" >> /etc/storage/profile
		[ -n "$alias2" ] && $echo 'alias '$alias2'="sh '${script_path}"'" >> /etc/storage/profile 
		$echo "新建快捷方式（$alias1或$alias2）成功"
		rm -f /etc/profile
		ln -sf /etc/storage/profile /etc/profile 
	
	fi

		if [ -z "`cat /etc/storage/started_script.sh | grep '/etc/storage/profile'`" ] ; then
			sed -i '3i\rm -rf /etc/profile && ln -sf /etc/storage/profile /etc/profile && source /etc/profile &' /etc/storage/started_script.sh
		fi
else

	if [ -z "$(cat /etc/profile | grep -- "$script_name")" ] ; then # 检查是否已添加快捷方式
		sed -i "/$script_name/d" /etc/profile # 删除已存在的快捷方式
		$echo 'alias '$alias1'="'"sh '${script_path}"'"' >> /etc/profile
		[ -n "$alias2" ] && $echo 'alias '$alias2'="'"sh '${script_path}"'"' >> /etc/profile 
		$echo "新建快捷方式（$alias1或$alias2）成功"
	
	
	fi
	
fi

source "/etc/profile"
$echo "刷新profile文件成功"

}




install_ (){
while true; do
clear
$echo "


安装easytier

【 1 】 在/etc目录下安装(适合root用户)

【 2 】 在/etc/storage目录下安装(适合Padavan系统)

【 3 】 在/data/etc目录下安装(适合小米路由系统)

【 4 】 在/jffs目录下安装(适合meilin系统)

【 5 】 在/usr/share目录下安装(适合Linux系统)

【 6 】 在当前用户目录下安装(适合非root用户)

【 7 】 在外置存储中安装

【 8 】 手动选择安装目录

【 0 】 退出安装

请选择【序号】（1 2 3 4 5 6 7 8 0）:
${RES_COLOR}"|sed 's/【/'$($echo ${ORANGE_COLOR}【)'/g;s/】/'$($echo 】${GREEN_COLOR})'/g'


read -n 1 re
case $re in
	1)  # 安装在/etc目录下
	set_dir='/etc/easytier'
	;;
	2)  # 安装在/etc/storage目录下
	set_dir='/etc/storage/easytier'
	;;
	3)  # 安装在/data/etc目录下
	set_dir='/data/etc/easytier'
	;;
	4)  # 安装在/jffs/目录下
	set_dir='/jffs/easytier'
	;;
	
	5)  # 安装在/usr/share目录下
	set_dir='/usr/share/easytier'
	;;
	
	6)  # 安装在当前用户目录下
	set_dir="$HOME/easytier"
	;;
	7)  # 安装在外置存储中
	set_usb_dir(){
		clear
		echo "请选择安装目录"
		du -hL /mnt | awk '{print " "NR" "$2"  "$1}'
		read -n 1 -p "请输入相应数字 > " num
		dir=$(du -hL /mnt | awk '{print $2}' | sed -n "$num"p)
		if [ -z "$dir" ];then
			echo "输入错误！请重新设置！"
			set_usb_dir4
		fi
	}
	set_usb_dir
	set_dir="$dir/easytier"
	;;
	8)  # 手动选择安装目录
	DIR_ "$set_dir"
	set_dir="$di/easytier"

	;;

	 0) # 退出安装
	 break  
	 ;;

	*)
	$echo "输入的序号有误！请重新选择"
	read re
	continue
	;;
esac

[ -d "$set_dir" ] || mkdir "$set_dir"

download_file="easytier2.sh
et_i.sh"
for i in $download_file;do
	[ ! -f "$set_dir/$i" ] && {
	script_download_ $i
	[ -f "/tmp/$i" ] && mv "/tmp/$i" "$set_dir/$i"
#	[ -f "/tmp/$i" ] && rm  "/tmp/$i" 
	}

done


sed -i '/#ET安装目录：/d' "${start_up}" >/dev/null 2>&1
sed -i '3i '#ET安装目录：" ${set_dir}"'' "${start_up}" #标记安装目录


bin_easytier_core="$set_dir/easytier_core"
bin_easytier_cli="$set_dir/easytier_cli"
script_easytier_sh="$set_dir/easytier2.sh"
script_et_sh="$set_dir/et_i.sh"
script_easytier_toml_sh="$set_dir/easytier_toml.sh"
while_easytier_script="$set_dir/while_easytier_script"


$echo "安装easytier完成"


break
done

}

temp_run_ (){
set_dir='/tmp/easytier/'
[ -d "$set_dir/easytier" ] || mkdir "$set_dir/easytier"
download_file "easytier2.sh
et_i.sh"
for i in $download_file;do
	[ ! -f "$set_dir/$i" ] && {
	script_download_ $i
	[ -f "/tmp/$i_tmp" ] && mv "/tmp/$i_tmp" "$set_dir/$i"
		[ -f "/tmp/$i_tmp" ] && rm  "/tmp/$i_tmp" 
	}
done

usage_3

}

usage_1 (){
while true; do

clear
$echo " 

【 1 】 安装

【 2 】 临时运行

【 0 】 取消

请选择【序号】（1 2 0）:
${RES_COLOR}"|sed 's/【/'$($echo ${ORANGE_COLOR}【)'/g;s/】/'$($echo 】${GREEN_COLOR})'/g'


read re
case $re in
	1) install_  ;; # 安装
	2) temp_run_ ;; # 临时运行
	"0") break ;; # 取消
esac
break
done


}

usage_2 () {
clear
while true;do

while_easytier_script=$(awk '/while_easytier_script/{match($0, /[^[:space:]]*dufs\.sh[^[:space:]]*/); print substr($0, RSTART, RLENGTH); exit}' "$start_up")
[ -f "${while_easytier_script}" ] || easytier2="/tmp/easytier/easytier2.sh"
[ -f "${easytier2}" ] || easytier2="$(cd $(dirname $0) && pwd)/easytier2.sh"
clear
$echo "

 启动方式:$show

 【 1 】 命令行方式

 【 2 】 配置文件方式

 【 3 】 web配置方式

 【 0 】 返回主菜单

 请选择【序号】（1 2 3）:
${RES_COLOR}"|sed 's/【/'$($echo ${ORANGE_COLOR}【)'/g;s/】/'$($echo 】${GREEN_COLOR})'/g'


read -n 1 re
case $re in
	1) command_line_options_ ;;
	2) configuration_file_ ;;
	3) web_configuration_ ;;
	0) break ;;
esac

done
}


command_line_options_ () {
clear

# [ ! -f "/tmp/easytier2.sh" ] && script_download_ 'easytier2.sh'

sc_ (){

echo="/bin/echo -e"

GREEN_COLOR='\033[0;32m' #绿色
YELLO_COLOR='\033[0;33m' #黄色
RED_COLOR='\033[5;31m' #红色
RES_COLOR='\033[0;0m' # 重置颜色

# a在函数中作为参数名称
# b在函数中作为参数值
# c在函数中作为参数和参数值

pid="$(pidof easytier-core)"
if [ ! -f "/tmp/et.ini" ];then
if [ -n "${pid}" ] ; then
if ps aux >/dev/null 2>&1 ; then
et="$(ps aux |grep "${pid}" |grep -v 'grep' | awk -F '/easytier-core' '{print $2}')"
else
et="$(cat /proc/${pid}/cmdline | awk '{print $1}' |sed '1d'|tr '\n' ' '|awk '{gsub(/ -/,"\n-");print}')"
fi
[ -z "$(cat "/tmp/et_web.ini" | grep -o '\-w')" ] && echo "$et" >/tmp/et.ini
fi
fi
conf=$(cat /tmp/et.ini)

while true ; do



clear

S_ (){ #单数据显示
local a=$1
# b=$(echo "$conf" | grep -- '^'$a' ' | awk '{print $2}')
b=$(echo "$conf" |  awk -v a="$a" '$0 ~ "^"a {print $2 ;exit}')
$echo "$YELLO_COLOR$b$RES_COLOR"
}

S_1 (){ #单数据显示
local a=$1
b=$(echo "$conf" | grep -- '^'$a' ' | awk -F ''$a'' '{print $2}')
$echo "$YELLO_COLOR$b$RES_COLOR"
}

M_ (){ #多数据显示
local a=$1
# b=$(echo "$conf" | grep -- "^$a" | awk '{print $2}')
b=$(echo "$conf" |  awk -v a="$a" '$0 ~ "^"a {print $2}')
for i in $b;do
$echo "\t\t$YELLO_COLOR$i$RES_COLOR"
done
}



SC_ (){ #显示打勾和打叉
local SC=$1
# Sc=$(echo "$conf" | grep -- "^$SC"|grep -v '#' )
Sc=$(echo "$conf" | grep -- "^$SC" )
 [ -n "$Sc" ] && S="${ORANGE_COLOR}✓${YELLO_COLOR}" || S=" ${GRAY_COLOR}"
$echo "$S"
}

LONG_ (){ #修改判断
local SC=$1
SC_ $1
while true ; do
if [ -n "$Sc" ] ; then

conf=$(echo "$conf" | sed -E '/'$SC'/d' )
else

conf=$(echo "$conf" | sed -E '1i '$SC'')
fi
break
done
}

LONG_2_LINE (){ #参数值选择
local a=$1
local line=$2
local d=$3

while true ; do
clear
#line="$(ifconfig | grep -- 'Link encap' |awk '{print $1}')"
line_psc=$(echo "$line" |wc -l)
i=1
for j in $line ;do
$echo "$i $j"
i=$(($i+1))
done

[ "$not" = 1 ] && $echo "${RED_COLOR}输入有误！重新输入${RES_COLOR}"
read -p "请选择对应的序号并按“回车”确认，开启/关闭该项则只按回车" choice

	c=$(echo "${conf}" |grep -- "${a}")
	c_safe=$(printf '%s' "${c}" | sed 's/[]\/$*.^[]/\\&/g')

not=0

if [ "$choice" -le "${line_psc}" ] ; then
b=$(echo "$line" | awk 'NR=='"$choice"'{print $0}')

	if [ -z "$c" ];then conf=$(echo "${conf}" | sed -E "1i ${a} ${b}");else conf=$(echo "${conf}" | sed -E "s|$c|${a} ${b}|");fi
break
else
if [ -z "$choice" ] ; then
	if [ -n "$(echo "${c}" | grep -o '#' )" ] ; then
		conf=$(echo "$conf" | sed -E "/${c_safe}/ s/^#//")
	else
		if [ -n "$(echo "${conf}" | grep -- "$a" )" ] ; then conf=$(echo "$conf" | sed -E "/${c_safe}/ s/^/#/");fi
	fi
break
else
not=1
#continue
fi
fi

done
}

LONG_3 (){ #参数值修改
local a=$1
local d=$2

while true ; do
	$echo "$d"
	# b=$(echo "$conf" | grep -- ''$a' ' | awk '{print $0}')
	b=$(echo "$conf" |  awk -v a="$a" '$0 ~ a " " {print $0}')
	read -p "将${b}修改成,或开启/关闭该项则只按回车：" b
	c=$(echo "${conf}" |grep -- ''${a}' ')
	c_safe=$(printf '%s' "${c}" | sed 's/[]\/$*.^[]/\\&/g')
	if [ -n "$b" ] ; then
		if [ -z "$c" ];then conf=$(echo "${conf}" | sed -E "1i ${a} ${b}");else conf=$(echo "${conf}" | sed -E "s|$c|${a} ${b}|");fi
		break
	else
		if [ -n "$(echo "${c}" | grep -o '#' )" ] ; then 
			conf=$(echo "$conf" | sed -E "/${c_safe}/ s/^#//")
		else
			if [ -n "$(echo "${conf}" | grep -- ''$a' ' )" ] ; then conf=$(echo "$conf" | sed -E "/${c_safe}/ s/^/#/");fi
		fi
		break
	fi
done
}

LONG_IP (){ #参数值IP修改
local a=$1
local d=$2

while true ; do
	$echo "$d"
	# b=$(echo "$conf" | grep -- ''$a' ' | awk '{print $0}')
	b=$(echo "$conf" |  awk -v a="$a" '$0 ~ a " " {print $0}')

	[ "$not2" = 1 ] && $echo "${RED_COLOR}输入的虚拟ipv4格式有误！${RES_COLOR}"
	read -p "将${b}修改成,或开启/关闭该项则只按回车：" b
	c=$(echo "${conf}" |grep -- "${a}")
	c_safe=$(printf '%s' "${c}" | sed 's/[]\/$*.^[]/\\&/g')
	not2=""
	if [ -n "$b" ] ; then
		if [ -z "$(echo $b|grep -Eo '[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+|[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+\/[0-9]+')" ]; then
			not2=1
			continue
		fi
		if [ -z "$c" ];then conf=$(echo "${conf}" | sed -E "1i ${a} ${b}");else conf=$(echo "${conf}" | sed -E "s|$c|${a} ${b}|");fi
		break
	else
		if [ -n "$(echo "${c}" | grep -o '#' )" ] ; then 
			conf=$(echo "$conf" | sed -E "/${c_safe}/ s/^#//")
		else
			if [ -n "$(echo "${conf}" | grep -- "$a" )" ] ; then conf=$(echo "$conf" | sed -E "/${c_safe}/ s/^/#/");fi
		fi
		break
	fi
done
}

ADD_IP_ROUTE (){ # 添加路由表

local a=$1

while true ; do

clear

# list=$(echo "$conf" | grep -- ''${a}' ' | awk  '{print $0}')
list=$(echo "$conf" |  awk -v a="$a" '$0 ~ a " " {print $0}')
z=0
if [ "$z" = 0 ] ; then add="输入$2" ;else add="继续添加$2" ;fi
$echo "$list"
$echo
$echo "$add，不添加则只按“回车”返回"
[ "${not1}" = 1 ] && $echo "${RED_COLOR}输入的格式有误！${RES_COLOR}如：192.168.1.0/24,10.10.10.2"
read b
if [ -z "$b" ] ; then
break
elif [ "$b" = "$(echo $b | grep -Eo '[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+\/[0-9]+\,[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+')" ] ; then
a_safe=$(printf '%s' "$a" | sed 's/[]\/$*.^[]/\\&/g')
b_safe=$(printf '%s' "$b" | sed 's/[]\/$*.^[]/\\&/g')
conf=$(echo "$conf" | sed -E "1i ${a_safe} ${b_safe}")
z=1
not1=0
else
not1=1

fi
done
}


ADD_ (){ # 添加

local a=$1

while true ; do

clear

# list=$(echo "$conf" | grep -- ''${a}' ' | awk  '{print $0}')
list=$(echo "$conf" |  awk -v a="$a" '$0 ~ a " " {print $0}')
z=0
if [ "$z" = 0 ] ; then add="输入$2" ;else add="继续添加$2" ;fi
$echo "$list"
$echo "$add，不添加则回车返回"
read b
if [ -z "$b" ] ; then
break
else
a_safe=$(printf '%s' "$a" | sed 's/[]\/$*.^[]/\\&/g')
b_safe=$(printf '%s' "$b" | sed 's/[]\/$*.^[]/\\&/g')
conf=$(echo "$conf" | sed -E "1i ${a_safe} ${b_safe}")
z=1
fi
done
}

ADDR_ (){ # 服务器地址添加

local a=$1

while true ; do

clear

# list=$(echo "$conf" | grep -- ''${a}' ' | awk  '{print$1,$2}')
list=$(echo "$conf" |  awk -v a="$a" '$0 ~ a " " {print $1,$2}')
e=0
if [ "$e" = 0 ] ; then add="输入$2" ;else add="继续添加$2" ;fi
$echo "$list"
$echo "$add，不添加则回车返回"

servers="tcp://public.easytier.top:11010
udp://public.easytier.top:11010
ws://public.easytier.top:11010
wg://public.easytier.top:11011"


line_servers=$(echo "$servers" | wc -l)
i=1
for s in $servers ; do
$echo "$i $s"
i=$(($i+1))
done
$echo "0 自定义服务地址"
echo
[ "$not3" = 1 ] && $echo "${RED_COLOR}输入序号格式有误，按任意键返回，继续输入${RES_COLOR}"
[ "$not3" = 2 ] && $echo "${RED_COLOR}输入的序号范围超出，按任意键返回，继续输入${RES_COLOR}"
read -p "请选择对应的序号并按“回车”确认，留空只按“回车”则返回" choice

not3=""
if [ -z "$choice" ] ; then
break #留空返回
elif [ -z "$(echo $choice| grep -Eo '[0-9]+')" ] ; then
not3=1
continue
elif [ "$choice" -gt "${line_servers}" ] ; then
not3=2
continue
elif [ "$choice" = "0" ] ; then
read -p "请输入自定义服务地址：" server
conf=$(echo "$conf" | sed -E '1i '${a}' '${server}'')
#server=$(echo "$servers" | awk 'NR=='"$choice"'{print $0}')
echo "server"
else
e=1
server=$(echo "$servers" | awk 'NR=='"$choice"'{print $0}')
echo "server"
conf=$(echo "$conf" | sed -E '1i '${a}' '${server}'')

fi

done

}



MODIFY_ (){ # 修改
local a=$1
not4=0
while true ;do
clear
$echo
$echo

i=1
list=''
list=$(echo "$conf" | grep -- ''${a}' ' | awk '{print $2}' )

list_psc=$(echo "$list"| wc -l )
for j in $list; do

if [ -n "$(echo "$conf" | grep -- ''${a}' ' | awk 'NR=='"$i"'{print $0}' | grep -- '#')" ] ; then

z=0
else
S=✅
z=1
fi

$echo "$S$i $j"
i=$(($i+1))
done
$echo
[ "${not4}" = 1 ] && $echo "${RED_COLOR}输入了字符有误，请输入数字！${RES_COLOR}"
[ "${not4}" = 2 ] && $echo "${RED_COLOR}超出选择范围，请重新输入！${RES_COLOR}"
[ "${not4}" = 3 ] && $echo "${RED_COLOR}0序列不存在，请重新输入！${RES_COLOR}"
read -p "选择要修改对就的序列号,跳过按回车" choice
if [ -n "$choice" ] ;then

if [ "${choice}" != "$(echo ${choice}|grep -oE '[0-9]+')" ] ; then
not4=1
continue
fi

if [ "${choice}" -gt "${list_psc}" ];then
not4=2
continue
fi

if [ "${choice}" = "0" ];then
not4=3
continue
fi


read -p "将${b_old}修改成,直接按回车可注释该项：" b_new
echo $b_new
b_old=$(echo "$conf" |grep -- ''${a}' ' | awk 'NR=='"$choice"'{print $2}')
c_old=$(echo "$conf" |grep -- ''${a}' ' | awk 'NR=='"$choice"'{print $0}') # 参数所在的行中所有的数据
a_safe=$(printf '%s' "$a" | sed 's/[]' '\/$*.^[]/\\&/g') # 进行转义，以便在sed命令中使用

b_old_safe=$(printf '%s' "${b_old}" | sed 's/[]\/$*.^[]/\\&/g')
c_old_safe=$(printf '%s' "${c_old}" | sed 's/[]\/$*.^[]/\\&/g')
b_new_safe=$(printf '%s' "${b_new}" | sed 's/[]\/$*.^[]/\\&/g')

if [ -z "${b_new}" ];then

#b_old_safe=$(printf '%s\n' "${b_old}" | sed 's/[&/\]/\\&/g')


if [ -n "$(echo ${c_old} | grep "#")" ] ; then
conf=$(echo "$conf" | sed -E "/${c_old_safe}/ s/^#//")
else
conf=$(echo "$conf" | sed -E "/${c_old_safe}/ s/^/#/")
fi

else


conf=$(echo "$conf" | sed -E "/${c_old_safe}/ s/^#//"| sed -E 's/'"${a_safe} ${b_old_safe}"'/'"${a_safe} ${b_new_safe}"'/')
fi
else
break
fi
done
}

DEL_ (){ #删除
local a=$1
not4=''
while true ;do
clear
$echo
$echo
i=1
list=''
list=$(echo "$conf" | grep -- ''${a}' ' | awk '{print $2}' )
list_psc=$(echo "${list}"| wc -l)
for j in ${list}; do
$echo "$i $j"
i=$(($i+1))
done
$echo
[ "${not4}" = 1 ] && $echo "${RED_COLOR}输入了字符有误，请输入数字！${RES_COLOR}"
[ "${not4}" = 2 ] && $echo "${RED_COLOR}超出选择范围，请重新输入！${RES_COLOR}"
[ "${not4}" = 3 ] && $echo "${RED_COLOR}0序列不存在，请重新输入！${RES_COLOR}"
read -p "选择要删除对就的序列号，返回则直接回车" choice

if [ -n "$choice" ] ; then

if [ "${choice}" != "$(echo ${choice}|grep -oE '[0-9]+')" ] ; then
not4=1
continue
fi

if [ "${choice}" -gt "${list_psc}" ];then
not4=2
continue
fi

if [ "${choice}" = "0" ];then
not4=3
continue
fi



c=$(echo "$conf" |grep -- ''${a}' ' | awk 'NR=='"$choice"'{print $0}')
c_safe=$(printf '%s' "$c" | sed 's/[]\/$*.^[]/\\&/g')
b_safe=$(printf '%s' "$b" | sed 's/[]\/$*.^[]/\\&/g')

#conf=$(echo "$conf" | sed -E "/${b_safe}/d")
conf=$(echo "$conf" | sed -E "/^${c_safe}/d")
else
break
fi


done
}

$echo "

---基础设置---

【 01 】 $(SC_ '-i')虚拟ipv4地址⇲：$(S_ '-i')
【 02 】 $(SC_ '--network-name')网络名称⇲：$(S_ '--network-name')
【 03 】 $(SC_ '--network-secret')网络密码⇲：$(S_ '--network-secret')
【 04 】 $(SC_ '-p')服务器⇲
$(M_ '-p')

 ---高级设置---

【 05 】 $(SC_ '--latency-first')开启延迟优先模式
【 06 】 $(SC_ '--use-smoltcp')使用用户态协议栈
【 07 】 $(SC_ '--enable-kcp-proxy')启用 KCP 代理
【 08 】 $(SC_ '--disable-kcp-input')禁用 KCP 输入
【 09 】 $(SC_ '--enable-quic-proxy')启用 QUIC代理
【 10 】 $(SC_ '--disable-quic-input')禁用 QUIC 输入
【 11 】 $(SC_ '--disable-p2p')禁用 P2P
【 12 】 $(SC_ '--bind-device')仅使用物理网卡
【 13 】 $(SC_ '--no-tun')无 TUN 模式
【 14 】 $(SC_ '--enable-exit-node')启用出口节点
【 15 】 $(SC_ '--relay-all-peer-rpc')转发RPC包
【 16 】 $(SC_ '--multi-thread')启用多线程
【 17 】 $(SC_ '--proxy-forward-by-system')系统转发
【 18 】 $(SC_ '--disable-encryption')禁用加密
【 19 】 $(SC_ '--disable-udp-hole-punching')禁用UDP打洞
【 20 】 $(SC_ '--accept-dns')启用魔法DNS
【 21 】 $(SC_ '--private-mode')启用私有模式
【 22 】 $(SC_ '--hostname')主机名⇲ ：$(S_ '--hostname')
【 23 】 $(SC_ '-n')本地子网代理CIDR⇲
$(M_ '-n')
【 24 】 $(SC_ '--vpn-portal')VPN Portal⇲：$(S_ '--vpn-portal')
【 25 】 $(SC_ '-l')监听地址⇲：
$(M_ '-l')
【 26 】 $(SC_ '--rpc-portal')RPC端口⇲：$(S_ '--rpc-portal')
【 27 】 $(SC_ '--rpc-portal-whitelist')RPC白名单⇲：
$(M_ '--rpc-portal-whitelist')
【 28 】 $(SC_ '--dev-name')TUN接口名称⇲：$(S_ '--dev-name')
【 29 】 $(SC_ '--mtu')MTU ⇲：$(S_ '--mtu')
【 30 】 $(SC_ '--relay-network-whitelist')网络白名单⇲：
$(M_ '--relay-network-whitelist')
【 31 】 $(SC_ '--manual-routes')自定义路由⇲：
$(M_ '--manual-routes')
【 32 】 $(SC_ '--socks5')socks5服务器⇲：$(S_ '--socks5')
【 33 】 $(SC_ '--exit-nodes')出口节点列表⇲：$(S_ '--exit-nodes')
【 34 】 $(SC_ '--mapped-listeners')监听映射⇲：
$(M_ '--mapped-listeners')
【 35 】 $(SC_ '-m')实例名称⇲：$(S_ '-m')
【 36 】 $(SC_ '--encryption-algorithm')选择加密类型：⇲：$(S_ '--encryption-algorithm')

请选择【序号】，并按回车，按's'保存，按'n'不保存
${RES_COLOR}"|sed 's/【/'$($echo "${ORANGE_COLOR}"【)'/g;s/】/】'$($echo "${GREEN_COLOR}")'/g'


read -n 2 choice

case $choice in 
 01) LONG_IP '-i' '--ipv4\n此VPN节点的IPv4地址。\n如果为空，则此节点将仅转发数据包，不会创建TUN设备\n'
 ;;
 02) LONG_3 '--network-name' '--network-name\n用于标识此VPN网络的网络名称'
 ;;
 03) LONG_3 '--network-secret' '--network-secret\n网络密钥，用于验证此节点属于VPN网络'
 ;;
 04)
while true ;do
 clear
 
echo "$conf" | grep -- '-p' | awk  '{print$1,$2}'
$echo
$echo " $(SC_ '-p')服务地址:"
$echo "最初要连接的对等节点"
$echo 
$echo "1 添加"
$echo "2 修改"
$echo "3 删除"
$echo "0 返回/按回车返回"
$echo
read -p " 输入（ 1 2 3 0 ）: " choice



case $choice in
1)
ADDR_ '-p' '服务地址'
;;
2)MODIFY_ '-p'
;;
3)DEL_ '-p'
;;
0|"") break
;;
esac
 done
 ;;
 
 05) LONG_ '--latency-first'
 ;;
 06) LONG_ '--use-smoltcp'
 ;; 
 07) LONG_ '--enable-kcp-proxy'
 ;;
 08) LONG_ '--disable-kcp-input'
 ;;
 09) LONG_ '--enable-quic-proxy'
 ;;
 10) LONG_ '--disable-quic-input'
 ;;
 11) LONG_ '--disable-p2p'
 ;;
 12) LONG_ '--bind-device'
 ;;
 13) LONG_ '--no-tun'
 ;;
 14) LONG_ '--enable-exit-node'
 ;;
 15) LONG_ '--relay-all-peer-rpc'
 ;;
 16) LONG_ '--multi-thread'
 ;;
 17) LONG_ '--proxy-forward-by-system'
 ;;
 18) LONG_ '--disable-encryption'
 ;;
 19) LONG_ '--disable-udp-hole-punching'
 ;;
 20) LONG_ '--accept-dns'
 ;;
 21) LONG_ '--private-mode'
 ;;
 22) LONG_3 '--hostname' $(S_ '--hostname')
 ;;
 23)
 while true ;do
 clear
 
echo "$conf" | grep -- '-n ' | awk  '{print $0}'
$echo
$echo " $(SC_ '-n')本地子网代理CIDR:"
$echo "将本地网络导出到VPN中的其他对等节点，例如：192.168.1.0/24。"
$echo "支持映射到其他CIDR，同时该值要加上'单引号，例如：'192.168.1.0/24->10.1.1.0/24' "
$echo "支持单个IP映射成其他IP，例如'192.168.1.1/32->10.1.1.1/32' "
$echo
$echo "1 添加"
$echo "2 修改"
$echo "3 删除"
$echo "0 返回/按回车返回"
$echo
read -p " 输入（ 1 2 3 0）: " choice

case $choice in
 1) ADD_ '-n' "\n本地子网代理CIDR:\n将本地网络导出到VPN中的其他对等节点，例如：192.168.1.0/24。\n支持映射到其他CIDR，同时该值要加上 ' 单引号，例如：'192.168.1.0/24->10.1.1.0/24' \n支持单个IP映射成其他IP，例如'192.168.1.1/32->10.1.1.1/32' "
 ;;
 2) MODIFY_ '-n'
;;
 3) DEL_ '-n'
 ;;
 0|"") break
 ;;
esac
 done
 echo
 ;;
 24) LONG_3 '--vpn-portal' "$(S_ '--vpn-portal')" ''定义VPN门户的URL，允许其他VPN客户端连接。例如：\n wg://0.0.0.0:11010/10.14.14.0/24''
 ;;
 25) 
 while true;do
  clear
 
echo "$conf" | grep -- '-l ' | awk  '{print $0}'
echo
$echo " 本地监听端口:"
echo 
$echo "1 添加"
$echo "2 修改"
$echo "3 删除"
$echo "0 返回/按回车返回"
read -p " 输入（ 1 2 3 0）: " choice

case $choice in
 1) ADD_ '-l' '本地监听端口，\n - 协议和端口对：<proto:port>，例如wg:11011，表示使用WireGuard协议在11011端口监听。\n - 端口号：<11010>，意味着tcp/udp将在11010端口监听，ws/wss将在11010和11011端口监听，wg将在11011端口监听。\n - URL：<tcp://0.0.0.0:11010>，其中tcp可以是tcp、udp、quic、kcp、ring、wg、ws、wss协议'
 ;;
 2) MODIFY_ '-l'
;;
 3) DEL_ '-l'
 ;;
 0|"") break
 ;;
esac
 
 
 done
 ;;
 26) LONG_3 '--rpc-portal' '用于管理的RPC门户地址。支持以下格式：\n - 0 表示随机端口 \n - 12345 表示在localhost的12345上监听 \n - 0.0.0.0:12345 表示在所有接口的12345上监听 \n 默认是 0，首先尝试 15888'
 ;;
 27)
while true;do
clear
 
echo "$conf" | grep -- '--rpc-portal-whitelist' | awk  '{print $0}'
echo
$echo " $(SC_ '--rpc-portal-whitelist')RPC门户白名单:"
echo 
$echo "1 添加"
$echo "2 修改"
$echo "3 删除"
$echo "0 返回/按回车返回"
read -p " 输入（ 1 2 3 0）: " choice

case $choice in
 1) ADD_ '--rpc-portal-whitelist' 'RPC门户白名单，仅允许这些地址访问RPC门户，例如：\n 127.0.0.1/32,127.0.0.0/8,::1/128'
 ;;
 2) MODIFY_ '--rpc-portal-whitelist'
 ;;
 3) DEL_ '--rpc-portal-whitelist'
 ;;
 0|"") break
 ;;
esac
 
 
 done
 ;;
 28) LONG_3 '--dev-name'
 ;;
 29) LONG_3 '--mtu' 
 ;;
 30)
while true;do
  clear
 
echo "$conf" | grep -- '--relay-network-whitelist'
echo
$echo " $(SC_ '--relay-network-whitelist')仅转发白名单网络的流量，支持通配符字符串。多个网络名称间可以使用英文空格间隔"
echo 
$echo "1 添加"
$echo "2 删除"
$echo "0 返回/按回车返回"
read -p " 输入（ 1 2 3 0 ）: " choice

case $choice in
1) 
c=$(echo "$conf" | grep -- '--relay-network-whitelist')
c_safe=$(printf '%s' "${c}" | sed 's/[]\/$*.^[]/\\&/g')

white_list=$(echo "$conf" | grep -- '--relay-network-whitelist' | tr ' ' '\n')
echo "$white_list"

while true;do


read -p "添加白名单网终名称，返回可直接回车" add
if [ -n "$add" ];then
#if [ -z "$(echo "$conf" | grep -- '--relay-network-whitelist')" ]; then
#white_list='--relay-network-whitelist'
#echo "$white_list"
#fi
white_list="$($echo "$white_list \n${add}")"
echo "$white_list"

else


b=$(echo ${white_list})
a='--relay-network-whitelist'
b_safe=$(printf '%s' "${b}" | sed 's/[]\/$*.^[]/\\&/g')
a_safe=$(printf '%s' "${a}" | sed 's/[]\/$*.^[]/\\&/g')
if [ -z "$(echo "$conf" | grep -- '--relay-network-whitelist')" ]; then
conf=$(echo "$conf" | sed -E '1i '"${a_safe} ${b_safe}"'' )

else
# sed -E 's/'"${a_safe} ${b_old_safe}"'/'"${a_safe} ${b_new_safe}"'/'
conf=$(echo "$conf" | sed -E 's/'"${c_safe}"'/'"${b_safe}"'/' )

fi
break

fi

done
;;

2)

c=$(echo "$conf" | grep -- '--relay-network-whitelist')
c_safe=$(printf '%s' "${c}" | sed 's/[]\/$*.^[]/\\&/g')

white_list=$(echo "$conf" | grep -- '--relay-network-whitelist' | tr ' ' '\n' | grep -v '\--relay-network-whitelist')
while true;do

i=1
for j in ${white_list} ;do
echo "$i $j"
i=$(($i+1))
done
echo 
read -p "请选择要删除的序列号，完成可直接回车返回" choice

if [ -n "${choice}" ] ; then

b=$(echo "${white_list}" | awk 'NR=='"${choice}"'{print $0}')
b_safe=$(printf '%s' "${b}" | sed 's/[]\/$*.^[]/\\&/g')

white_list=$(echo "${white_list}" | sed -E "/${b_safe}/d")
else
b=$(echo ${white_list})
a='--relay-network-whitelist'
b_safe=$(printf '%s' "${b}" | sed 's/[]\/$*.^[]/\\&/g')
a_safe=$(printf '%s' "${a}" | sed 's/[]\/$*.^[]/\\&/g')
conf=$(echo "$conf" | sed -E 's/'"${c_safe}"'/'"${a_safe} ${b_safe}"'/' )
read r
echo "$conf"
break
fi
done

 ;;
 0|"")
 break
 ;;
esac

 
 done
 ;;
 31)
while true;do
  clear
 
echo "$conf" | grep -- '--manual-routes' | awk  '{print $0}'
echo
$echo " $(SC_ '--manual-routes')手动分配路由CIDR，将禁用子网代理和从对等节点传播的wireguard路由"
echo 
$echo "1 添加"
$echo "2 修改"
$echo "3 删除"
$echo "0 返回/按回车返回"
read -p " 输入（ 1 2 3 0）: " choice

case $choice in
 1) ADD_ '--manual-routes' '手动分配路由CIDR，将禁用子网代理和从对等节点传播的wireguard路由'
 ;;
 2) MODIFY_ '--manual-routes'
 ;;
 3) DEL_ '--manual-routes'
 ;;
 0|"") break
 ;;
esac
 
 
 done
 ;;
 32)
LONG_3 '--socks5' '启用 socks5 服务器，允许 socks5 客户端访问虚拟网络。格式: <端口>，例如：1080'
 ;;
 33)
while true;do
clear
$echo "转发所有流量的出口节点，虚拟IPv4地址，优先级由列表顺序决定"


echo "$conf" | grep -- '--exit-nodes' | awk  '{print $0}'
echo
$echo " $(SC_ '--exit-nodes')监听映射:"
echo 
$echo "1 添加"
$echo "2 修改"
$echo "3 删除"
$echo "0 返回/按回车返回"
read -p " 输入（ 1 2 3 0）: " choice

case $choice in
 1) ADD_ '--exit-nodes' '转发所有流量的出口节点，虚拟IPv4地址，优先级由列表顺序决定'
 ;;
 2) MODIFY_ '--exit-nodes'
;;
 3) DEL_ '--exit-nodes'
 ;;
 0|"") break
 ;;
esac

done

echo
 
 ;;
 34)
 while true;do
clear
 
echo "$conf" | grep -- '---mapped-listeners' | awk  '{print $0}'
echo
$echo " 手动指定监听器的公网地址，其他节点可以使用该地址连接到本节点。\n例如：tcp://123.123.123.123:11223，可以指定多个。"
echo 
$echo "1 添加"
$echo "2 修改"
$echo "3 删除"
$echo "0 返回/按回车返回"
read -p " 输入（ 1 2 3 0）: " choice

case $choice in
 1) ADD_ '--mapped-listeners' 'RPC门户白名单，仅允许这些地址访问RPC门户，例如：\n 127.0.0.1/32,127.0.0.0/8,::1/128'
 ;;
 2) MODIFY_ '--mapped-listeners'
 ;;
 3) DEL_ '--mapped-listeners'
 ;;
 0|"") break
 ;;
esac
 
 
 done
 
 ;;
 35) LONG_3 '-m' '实例名称，用于在同一台机器上标识此VPN节点 '
 ;;
 36)
 encryption="xor
 chacha20
 aes-gcm
 aes-gcm-256
 openssl-aes128-gcm
 openssl-aes256-gcm
 openssl-chacha20"
  LONG_2_LINE '--encryption-algorithm' "$encryption" '选择加密类型，默认是aes-gcm'
 ;;
 n)
 break
 ;;
 s)
echo $conf
echo "$conf"

while true;do

echo "$conf" > /tmp/et.ini
break 2

done
 ;;
 "")
echo "$conf" > /tmp/et.ini
parameter=$(echo "$conf"|grep -v '#' | sort | tr '\n' ' '| tr -d "\'")

[ -n "$(pidof easytier-core)" ] && killall easytier-core 2>/dev/null
killall while_easytier_script 2>/dev/null

$echo "$parameter" >/tmp/et_.ini

find_install_dir=$(awk '$0 ~ /#ET安装目录/ {print $2 ; exit}' "$start_up" )
[ -f "${find_install_dir}/easytier2.sh" ] || find_install_dir="$(cd $(dirname $0) && pwd)"
[ -f "${find_install_dir}/easytier2.sh" ] || find_install_dir="/tmp/easytier/easytier"
[ -f "${find_install_dir}/easytier2.sh" ] || find_install_dir="/tmp/easytier"

sh "$find_install_dir/easytier2.sh" $parameter &

break


esac

done

}

sc_




}

configuration_file_ () {

clear
$echo "

 配置文件方式

【 1 】 /etc/easytier.toml
【 2 】 /etc/easytier/easytier.toml
【 3 】 /etc/storage/easytier.toml
【 4 】 /etc/storage/easytier/easytier.toml
【 5 】 /tmp/easytier.toml
【 6 】 $(cd $(dirname $0) && pwd)/easytier.toml
【 7 】 自定义配置文件路径
【 0 】(回车键) 返回到启动方式菜单 

 请选择对应的序号：
${RES_COLOR}"|sed 's/【/'$($echo ${ORANGE_COLOR}【)'/g;s/】/'$($echo 】${GREEN_COLOR})'/g'

read re
while true ; do
case $re in
	1) file_path='/etc/easytier.toml';;
	2) file_path='/etc/easytier/easytier.toml';;
	3) file_path='/etc/storage/easytier.toml';;
	4) file_path='/etc/storage/easytier/easytier.toml';;
	5) file_path='/tmp/easytier.toml';;
	6) file_path='/tmp/easytier.toml';;
	0) break ;;
	7)
	f=""
	while true ; do
	[ "${f}" = 2 ] && $echo "输入配置文件路径有误，请重新输入"
	read -p "请输入配置文件路径：" file_path
	if [ "$file_path"  != "$(echo $file_path | grep '/' )" ] ;then
	f=2
	continue
  fi
	done
  ;;
	*) $echo "输入的序号有误！请重新选择"
	read re
	continue
  ;;
esac

if [ -n "$(which nano)" ] ; then edit=nano ;else edit=vi;fi

while true ;do
clear
f=''
$echo
$echo
$echo "是否立即对配置文件编辑"
$echo "1 立即编辑"
$echo "0 不编辑"
$echo
[ "${f}" = 2 ] && $echo "请在1和0选择！"
read re
case $re in
	1) $edit "${file_path}"
	break
	;;
	0)
	break
	;;
	*) f=2
	continue
	;;
esac
done

while true ;do
clear
f=''
$echo
$echo
$echo "是否立即运行"
$echo "1 立即运行"
$echo "0 不运行"
$echo
[ "${f}" = 2 ] && $echo "请在1和0选择！"
read re
case $re in
	1)
killall easytier-core 2>/dev/null
killall while_easytier_script 2>/dev/null
$echo "-c ${file_path}" >/tmp/et_.ini
sh "/tmp/easytier2.sh" -c "${file_path}" &
	break
	;;
	0)
	break
	;;
	*) f=2
	continue
	;;
esac
done


break 2

done
}

web_configuration_ (){


echo="/bin/echo -e"
GREEN_COLOR='\033[0;32m' #绿色
YELLO_COLOR='\033[0;33m' #黄色
RED_COLOR='\033[5;31m' #红色
RES_COLOR='\033[0;0m' # 重置颜色
# a在函数中作为参数名称
# b在函数中作为参数值
# c在函数中作为参数和参数值

if [ ! -f "/tmp/et_web.ini" ] || [ -z "$(cat /tmp/et_web.ini|grep -o '-' )" ];then
if [ -n "$(pidof easytier-core)" ] ; then
if ps aux >/dev/null 2>&1 ; then
et_web="$(ps aux |grep "$(pidof easytier-core)" |grep -v 'grep' |awk -F '/easytier-core' '{print $2}')" 
else
et_web="$(cat /proc/$(pidof easytier-core)/cmdline | awk '{print $1}' |sed '1d'|tr '\n' ' '|awk '{gsub(/ -/,"\n-");print}')" 
fi
[ -z "$(cat "/tmp/et_web.ini" | grep -o '\-w')" ] && echo "${et_web}" >/tmp/et_web.ini
fi
fi



conf=$(cat /tmp/et_web.ini) >/dev/null 2>&1


while true ;do


clear

S_ (){ #单数据显示
local a=$1
b=$(echo "$conf" | grep -- '^'$a' ' | awk '{print $2}')
$echo "$YELLO_COLOR$b$RES_COLOR"
}


SC_ (){ #显示打勾和打叉
local SC=$1
Sc=$(echo "$conf" | grep -- "^$SC"|grep -v '#' )
 [ -n "$Sc" ] && S="[${GREEN_COLOR}✓${RES_COLOR}]" || S='[ ]'
echo $S
}

LONG_ (){ #修改判断
local SC=$1
SC_ $1
while true ; do
if [ -n "$Sc" ] ; then

conf=$(echo "$conf" | sed -E '/'$SC'/d' )
else

conf=$(echo "$conf" | sed -E '1i '$SC'')
fi
break
done
}

LONG_3 (){ #参数值修改
local a=$1
local d=$2

while true ; do
	$echo "$d"
	b=$(echo "$conf" | grep -- ''$a' ' | awk '{print $0}')
	read -p "将${b}修改成,或开启/关闭该项则只按回车：" b
	c=$(echo "${conf}" |grep -- ''${a}' ')
	c_safe=$(printf '%s' "${c}" | sed 's/[]\/$*.^[]/\\&/g')
	if [ -n "$b" ] ; then
		if [ -z "$c" ];then conf=$(echo "${conf}" | sed -E "1i ${a} ${b}");else conf=$(echo "${conf}" | sed -E "s|$c|${a} ${b}|");fi
		break
	else
		if [ -n "$(echo "${c}" | grep -o '#' )" ] ; then 
			conf=$(echo "$conf" | sed -E "/${c_safe}/ s/^#//")
		else
			if [ -n "$(echo "${conf}" | grep -- ''$a' ' )" ] ; then conf=$(echo "$conf" | sed -E "/${c_safe}/ s/^/#/");fi
		fi
		break
	fi
done
}

$echo
$echo
$echo "web配置方式"
$echo
$echo "1 $(SC_ '-w')Web服务器地址和用户名$(S_ '-w')"
$echo
$echo "2 $(SC_ '--machine-id')连接web控制台时识别此设备的唯一标识(UUID)，用于下发配置文件$(S_ '--machine-id')"
$echo
$echo "3 $(SC_ '--hostname')用于标识此设备的主机名 $(S_ '--hostname')"
$echo
$echo "↵(回车键) 返回到启动方式菜单 "
$echo
$echo "请选择序号，并按回车，按's'保存，按'n'不保存"

read choice

case $choice in
	1) LONG_3 '-w' '\nWeb配置服务器地址。（-w 参数）\n自建Web服务器\n输入格式：udp://服务器地址:22020/账户名\n官方Web服务器 输入格式：账户名\n官方Web控制台：https://easytier.cn/web'
	;;
	2) LONG_3 '--machine-id' '连接web控制台时识别此设备的唯一标识，用于下发配置文件'
	;;
	3) LONG_3 '--hostname' '用于标识此设备的主机名 （--hostname 参数）'
	;;
	s) 
echo "$conf" > /tmp/et_web.ini
break
	;;
	n)
break
	;;
	"")
echo "$conf" > /tmp/et_web.ini
echo "$conf" > /tmp/et_.ini
parameter=$(echo "$conf"|grep -v '#' | sort | tr '\n' ' ')
[ -n "$(pidof easytier-core)" ] && killall easytier-core
killall while_easytier_script 2>/dev/null
sh "/tmp/easytier2.sh" $parameter &
break
	;;
esac
done

}



usage_3 () {

[ ! -f "/tmp/et_.ini" ] && usage_2

while true; do
clear


$echo
$echo
$echo
$echo '开机自启方式'
$echo
$echo
$echo "${BLUE_COLOR}1 ${GREEN_COLOR}开机启动方式${PINK_COLOR}${RES_COLOR}\n"
$echo "${BLUE_COLOR}2 ${GREEN_COLOR}调度任务方式${PINK_COLOR}${RES_COLOR}\n"
[ -f "/etc/storage/started_script.sh" ]  && $echo "${BLUE_COLOR}3 ${GREEN_COLOR}padavan系统easytier配置保存${RES_COLOR}\n"
$echo "${BLUE_COLOR}4 ${GREEN_COLOR}创建快捷方式“et_i或et_”${RES_COLOR}\n"
$echo "${BLUE_COLOR}0 ${GREEN_COLOR}返回主页${RES_COLOR}\n"
$echo
$echo "${BLUE_COLOR}请选择对应的序列${RES_COLOR}"
read choice
case $choice in
1) svn_usage_1
;;
2) svn_usage_2
;;
3) [ -f "/etc/storage/started_script.sh" ] && mtd_storage.sh save
;;
4) svn_usage_4
;;
0|"") break
esac

done

}


svn_usage_1 (){

find_install_dir=$(awk '$0 ~ /#ET安装目录/ {print $2 ; exit}' "$start_up" )

if [ -z "${find_install_dir}" ] ; then
install_
find_install_dir="${set_dir}"


[ ! -f "${bin_easytier_core}" ] && cp "/tmp/easytier-core" "${bin_easytier_core}"
[ ! -f "${bin_easytier_cli}" ] && cp "/tmp/easytier-cli" "${save_easytier_cli}"




fi



echo -e "#!/bin/sh\nwhile true;do sh ${find_install_dir}/easytier2.sh $(cat "/tmp/et_.ini"|grep -v '#' | sort | tr '\n' ' ');sleep 91;done" > "${find_install_dir}/while_easytier_script"
[ ! -x "${find_install_dir}/while_easytier_script" ] && chmod +x "${find_install_dir}/while_easytier_script"
killall while_easytier_script
${find_install_dir}/while_easytier_script &


startd=$(cat "$start_up")

startd=$(echo "${startd}" | sed '/easytier2.sh/d')
startd=$(echo "${startd}" | sed '/easytier2.sh/d')
startd=$(echo "${startd}" | sed '/while_easytier_script/d')
startd=$(echo "${startd}" | sed '3i '"${find_install_dir}/while_easytier_script &"'')


echo "${startd}" > "$start_up"

read re

}

svn_usage_2 (){

find_install_dir=$(awk '$0 ~ /#ET安装目录/ {print $2 ; exit}' "$start_up" )

if [ -z "${find_install_dir}" ] ; then
install_
find_install_dir="${set_dir}"

[ ! -f "${bin_easytier_core}" ] && cp "/tmp/easytier-core" "${bin_easytier_core}"
[ ! -f "${bin_easytier_cli}" ] && cp "/tmp/easytier-cli" "${save_easytier_cli}"


fi


parameter=""
parameter="sh ${easytier_sh} $(cat "/tmp/et_.ini"|grep -v '#' | sort | tr '\n' ' ')"
sed -i '/easytier2.sh/d' "$cron"

sed -i '/while_easytier_script/d' "${start_up}"

echo '*/5 * * * * '$parameter'' >> "$cron"
cat $cron

killall while_easytier_script 2>/dev/null

read re
}

svn_usage_4 (){


profile_ "$set_dir/et_i.sh" 'et_' 'et_i'

}

usage_4 (){
	
	

	if [ -f "/tmp/et_.ini" ] && [ -n "$(cat /tmp/et_.ini |grep -o '-')" ] ; then
#	 sh /tmp/easytier2.sh $(cat "/tmp/et.ini"|grep -v '#' | sort | tr '\n' ' '| tr -d "\'") || sh ${easytier_sh} $(cat "/tmp/et.ini"|grep -v '#' | sort | tr '\n' ' '| tr -d "\'")

	find_install_dir=$(awk '$0 ~ /#ET安装目录/ {print $2 ; exit}' "$start_up" )
	
	if [ -z "${find_install_dir}" ] ; then 
	sh "${find_install_dir}/easytier2.sh" $(cat "/tmp/et_.ini"|grep -v '#' | sort | tr '\n' ' '| tr -d "\'")
	elif [ -f "$(cd $(dirname $0) && pwd)/easytier2.sh" ] ; then
	
	sh "$(cd $(dirname $0) && pwd)/easytier2.sh" $(cat "/tmp/et_.ini"|grep -v '#' | sort | tr '\n' ' '| tr -d "\'")
	else
	sh /tmp/easytier2.sh $(cat "/tmp/et_.ini"|grep -v '#' | sort | tr '\n' ' '| tr -d "\'")
	fi
	else
	usage_1
	fi
}

usage_5 () {

$echo
$echo "对等节点信息"
easytier-cli peer | sed '{
s/hostname/主 机 名/g
s/cost/连接/g
s/lat_ms/延  迟/g
s/loss_rate/ 丢 包 率/g
s/rx_bytes/  上 传 /g
s/tx_bytes/  下 载 /g
s/nat_type/nat 类型/g
s/FullCone/全 锥 型/g
s/PortRestricted/端口限制锥型  /g
s/NoPat/无PAT/g
s/Unknown/ 未 知 /g
s/Restricted/限制锥型  /g
s/Symmetric/对 称 型 /g
s/version/版 本  /g
s/tunnel_proto/隧 道 协 议 /g
s/Local/本 机/g
}'
$echo
$echo "本机信息"
easytier-cli node
$echo
$echo "proxy"
easytier-cli proxy


read -n 1
}

usage_6 (){
	
	killall easytier-core >/dev/null 2>&1
	killall while_easytier_script >/dev/null 2>&1

}



usage_7 (){

clear

$echo "1 全部移除\n"
$echo "2 只移除easytier开机启动\n"
$echo "3 只移除在调度计划中的easytier2.sh字样\n"
$echo "4 只删除easytier文件\n"
$echo "5 移除快捷方式et_和et_i\n"
$echo "0 返回主页\n"
$echo

while true ; do

read -p "请选择序号(0 返回主页)" uninstall
case $uninstall in
1) 
[  -f "${easytier_sh}" ] && rm -rf /tmp/easytier2.sh ${easytier_sh}
[  -f "/tmp/easytier" ] && rm -rf /tmp/easytier


[ -f "${save_easytier}" ] && rm -rf "${save_easytier}"
[ -f "${save_easytier_cli}" ] && rm -rf "${save_easytier_cli}"
[ -n "$(pidof easytier)" ] && killall easytier
sed -i '/while_easytier_script/d' "${start_up}"
sed -i '/et_i.sh/d' "/etc/profile"
sed -i '/et_.sh/d' "/etc/profile"
sed -i '/easytier2.sh/d' "${cron}"
sed -i '/easytier2.sh/d' "/tmp/script/_opt_script_check"
$echo "${GREEN_COLOR}卸载完成${RES_COLOR}"
sleep 1
return
;;
2)

if ( [ -f "/etc/storage/started_script.sh" ] && [ "`nvram get sw_mode`" = "1" ] ) ; then
sed -Ei '/easytier2.sh/d' "/etc/storage/post_iptables_script.sh" && $echo "${GREEN_COLOR}移除成功！${RES_COLOR}"
fi
sed -Ei '/easytier2.sh/d' "${start_up}" && $echo "${GREEN_COLOR}移除成功！${RES_COLOR}"


continue
;;
3)
sed -Ei '/easytier2.sh/d' "${cron}" && $echo "${GREEN_COLOR}移除成功！${RES_COLOR}"
continue
;;
4)
[ -f "${save_easytier}" ] && rm -rf "${save_easytier}" && $echo "${GREEN_COLOR}移除成功！${RES_COLOR}"
[ -f "${save_easytier_cli}" ] && rm -rf "${save_easytier_cli}" && $echo "${GREEN_COLOR}移除成功！${RES_COLOR}"
;;
5)
sed -i '/et_i.sh/d' "/etc/profile"
sed -i '/et_.sh/d' "/etc/profile"
[  -f "${et_i_sh}" ] && rm ${et_i_sh}

;;
0|"")

return
;;
*)
$echo "${PINK_COLOR} 你输入的序号有误！"
continue
;;
esac

done




}
usage_h (){
	clear
	
$echo "
一个完整的全网状P2P VPN，只需一个命令即可将所有设备连接到一个网络中。

用法: easytier-core [选项]

选项:
  -w, --config-server <CONFIG_SERVER>
          配置服务器地址，允许的格式：
          完整URL: --config-server udp://127.0.0.1:22020/admin，'udp' 可以替换为 tcp, ws, wss（当配置服务器的ws被代理到wss时）
          仅用户名: --config-server admin，将使用官方服务器
           [环境变量: ET_CONFIG_SERVER=]
      --machine-id <MACHINE_ID>
          用于识别此设备的机器ID，用于断开后恢复配置，必须唯一且固定。默认从持久化的本地状态加载；首次启动时可能从系统信息迁移或生成，然后保持固定。
           [环境变量: ET_MACHINE_ID=]
  -c, --config-file <CONFIG_FILE>...
          配置文件路径，注意：命令行参数设置的选项将覆盖配置文件中的选项 [环境变量: ET_CONFIG_FILE=]
      --config-dir <CONFIG_DIR>
          加载目录中所有.toml文件以启动网络实例，并将接收到的配置存储在此目录中。 [环境变量: ET_CONFIG_DIR=]
      --network-name <NETWORK_NAME>
          用于标识此VPN网络的网络名称 [环境变量: ET_NETWORK_NAME=]
      --network-secret <NETWORK_SECRET>
          网络密钥，用于验证此节点属于该VPN网络 [环境变量: ET_NETWORK_SECRET=]
  -i, --ipv4 <IPV4>
          此VPN节点的IPv4地址，如果为空，此节点将仅转发数据包，不会创建TUN设备 [环境变量: ET_IPV4=]
      --ipv6 <IPV6>
          此VPN节点的IPv6地址，可与IPv4一起用于双栈操作 [环境变量: ET_IPV6=]
      --ipv6-public-addr-provider [<IPV6_PUBLIC_ADDR_PROVIDER>]
          与其他对等节点共享此节点的公共IPv6子网，以便它们可以获取公共IPv6地址（仅限Linux） [环境变量: ET_IPV6_PUBLIC_ADDR_PROVIDER=] [可能的值: true, false]
      --ipv6-public-addr-auto [<IPV6_PUBLIC_ADDR_AUTO>]
          从共享其IPv6子网的对等节点自动获取公共IPv6地址 [环境变量: ET_IPV6_PUBLIC_ADDR_AUTO=] [可能的值: true, false]
      --ipv6-public-addr-prefix <IPV6_PUBLIC_ADDR_PREFIX>
          手动指定要共享的公共IPv6子网，而不是从系统路由自动检测 [环境变量: ET_IPV6_PUBLIC_ADDR_PREFIX=]
  -d, --dhcp [<DHCP>]
          由EasyTier自动确定和设置IP地址，IP地址默认从10.0.0.1开始。警告：如果使用DHCP时网络中存在IP冲突，IP将自动更改。 [环境变量: ET_DHCP=] [可能的值: true, false]
  -p, --peers [<PEERS>...]
          最初要连接的对等节点 [环境变量: ET_PEERS=]
  -e, --external-node <EXTERNAL_NODE>
          使用公共共享节点来发现对等节点 [环境变量: ET_EXTERNAL_NODE=]
  -n, --proxy-networks <PROXY_NETWORKS>
          将本地网络导出到VPN中的其他对等节点，例如：10.0.0.0/24。
          还支持将代理网络映射到其他CIDR，例如：10.0.0.0/24->192.168.0.0/24
          其他对等节点可以使用IP 192.168.0.1访问10.0.0.1
           [环境变量: ET_PROXY_NETWORKS=]
  -l, --listeners [<LISTENERS>...]
          用于接受连接的监听器，允许的格式：
          端口号: <11010>。表示tcp/udp将在11010端口监听，ws/wss将在11010和11011端口监听，wg将在11011端口监听
          URL: <tcp://0.0.0.0:11010>。tcp可以是tcp, udp, ring, wg, ws, wss, quic, faketcp
          协议和端口对: <proto:port>。wg:11011表示使用wireguard协议在11011端口监听。url和proto:port可以出现多次。
           [环境变量: ET_LISTENERS=]
      --mapped-listeners [<MAPPED_LISTENERS>...]
          手动指定监听器的公网地址，其他节点可以使用此地址连接到本节点。例如：tcp://123.123.123.123:11223，可以指定多个。 [环境变量:
          ET_MAPPED_LISTENERS=]
      --no-listener
          不在任何端口监听，仅连接到对等节点 [环境变量: ET_NO_LISTENER=]
      --hostname <HOSTNAME>
          用于标识此设备的主机名 [环境变量: ET_HOSTNAME=]
  -m, --instance-name <INSTANCE_NAME>
          实例名称，用于在同一台机器上标识此VPN节点 [环境变量: ET_INSTANCE_NAME=]
      --vpn-portal <VPN_PORTAL>
          定义VPN门户的URL，允许其他VPN客户端连接。示例：wg://0.0.0.0:11010/10.14.14.0/24，表示VPN门户是一个在vpn.example.com:11010监听的wireguard服务器，VPN客户端位于10.14.14.0/24网络中 [环境变量: ET_VPN_PORTAL=]
      --default-protocol <DEFAULT_PROTOCOL>
          连接到对等节点时使用的默认协议 [环境变量: ET_DEFAULT_PROTOCOL=]
  -u, --disable-encryption [<DISABLE_ENCRYPTION>]
          禁用对等节点通信加密，默认为false，必须与对等节点设置相同 [环境变量: ET_DISABLE_ENCRYPTION=] [可能的值: true, false]
      --encryption-algorithm <ENCRYPTION_ALGORITHM>
          要使用的加密算法，支持：'', 'xor', 'chacha20', 'aes-gcm', 'aes-gcm-256', 'openssl-aes128-gcm', 'openssl-aes256-gcm', 'openssl-chacha20'。空字符串表示默认（aes-gcm）
          [环境变量: ET_ENCRYPTION_ALGORITHM=] [可能的值: xor, aes-gcm, aes-256-gcm, chacha20]
      --multi-thread [<MULTI_THREAD>]
          使用多线程运行时，默认为单线程 [环境变量: ET_MULTI_THREAD=] [可能的值: true, false]
      --multi-thread-count <MULTI_THREAD_COUNT>
          要使用的线程数，默认为2，仅在启用多线程时有效，必须大于2 [环境变量: ET_MULTI_THREAD_COUNT=]
      --disable-ipv6 [<DISABLE_IPV6>]
          不使用IPv6 [环境变量: ET_DISABLE_IPV6=] [可能的值: true, false]
      --dev-name <DEV_NAME>
          可选的TUN接口名称 [环境变量: ET_DEV_NAME=]
      --mtu <MTU>
          TUN设备的MTU，非加密默认为1380，加密默认为1360 [环境变量: ET_MTU=]
      --latency-first [<LATENCY_FIRST>]
          延迟优先模式，将尝试使用最低延迟路径中继流量，默认使用最短路径 [环境变量: ET_LATENCY_FIRST=] [可能的值: true, false]
      --exit-nodes [<EXIT_NODES>...]
          转发所有流量的出口节点，虚拟IPv4地址，优先级由列表顺序决定 [环境变量: ET_EXIT_NODES=]
      --enable-exit-node [<ENABLE_EXIT_NODE>]
          允许此节点成为出口节点 [环境变量: ET_ENABLE_EXIT_NODE=] [可能的值: true, false]
      --proxy-forward-by-system [<PROXY_FORWARD_BY_SYSTEM>]
          通过系统内核将数据包转发到代理网络，禁用网络代理的内部NAT [环境变量: ET_PROXY_FORWARD_BY_SYSTEM=] [可能的值: true, false]
      --no-tun [<NO_TUN>]
          不创建TUN设备，可以使用子网代理访问节点 [环境变量: ET_NO_TUN=] [可能的值: true, false]
      --use-smoltcp [<USE_SMOLTCP>]
          为子网代理和KCP代理启用smoltcp协议栈 [环境变量: ET_USE_SMOLTCP=] [可能的值: true, false]
      --manual-routes [<MANUAL_ROUTES>...]
          手动分配路由CIDR，将禁用子网代理和从对等节点传播的wireguard路由。例如：192.168.0.0/16 [环境变量: ET_MANUAL_ROUTES=]
      --relay-network-whitelist [<RELAY_NETWORK_WHITELIST>...]
          仅转发来自白名单网络的流量，支持通配符字符串，多个网络名称可以用空格分隔。
          如果本地网络（由network_name分配）不在白名单中，如果没有其他可用路由路径，流量仍然可以转发。
          如果此参数为空，则禁用转发。默认情况下，允许所有网络。
          例如：'*'（所有网络），'def*'（前缀为'def'的网络），'net1 net2'（仅允许net1和net2）
           [环境变量: ET_RELAY_NETWORK_WHITELIST=]
      --p2p-only [<P2P_ONLY>]
          仅与已建立P2P连接的对等节点通信 [环境变量: ET_P2P_ONLY=] [可选值: true, false]
      --lazy-p2p [<LAZY_P2P>]
          仅在流量实际需要时才尝试建立P2P连接；标记为need-p2p的对等节点仍主动连接 [环境变量: ET_LAZY_P2P=] [可选值: true, false]
      --disable-p2p [<DISABLE_P2P>]
          禁用普通自动P2P；仍与标记为need-p2p的对等节点建立P2P，其他对等节点不应主动连接到此节点 [环境变量: ET_DISABLE_P2P=] [可选值: true,
          false]
      --disable-udp-hole-punching [<DISABLE_UDP_HOLE_PUNCHING>]
          禁用UDP打洞 [环境变量: ET_DISABLE_UDP_HOLE_PUNCHING=] [可选值: true, false]
      --disable-tcp-hole-punching [<DISABLE_TCP_HOLE_PUNCHING>]
          禁用TCP打洞 [环境变量: ET_DISABLE_TCP_HOLE_PUNCHING=] [可选值: true, false]
      --disable-sym-hole-punching [<DISABLE_SYM_HOLE_PUNCHING>]
          如果为true，禁用对称NAT（NAT4）的UDP NAT打洞，该功能基于生日攻击，可能被ISP阻止。 [环境变量: ET_DISABLE_SYM_HOLE_PUNCHING=] [可选值: true,
          false]
      --disable-upnp [<DISABLE_UPNP>]
          禁用符合条件的监听器的运行时UPnP/NAT-PMP端口映射；默认启用自动端口映射 [环境变量: ET_DISABLE_UPNP=] [可选值: true, false]
      --enable-udp-broadcast-relay [<ENABLE_UDP_BROADCAST_RELAY>]
          仅限Windows：从物理接口捕获本地UDP广播数据包并转发到EasyTier对等节点。帮助游戏在本地网络中找到房间。需要管理员权限。
          [环境变量: ET_ENABLE_UDP_BROADCAST_RELAY=] [可选值: true, false]
      --relay-all-peer-rpc [<RELAY_ALL_PEER_RPC>]
          转发所有对等节点RPC数据包，即使该对等节点不在中继网络白名单中。这可以帮助不在中继网络白名单中的对等节点建立P2P连接。 [环境变量:
          ET_RELAY_ALL_PEER_RPC=] [可选值: true, false]
      --need-p2p [<NEED_P2P>]
          声明其他对等节点应主动与此节点建立P2P连接，即使它们启用了lazy-p2p [环境变量: ET_NEED_P2P=] [可选值: true, false]
      --socks5 <SOCKS5>
          启用SOCKS5服务器，允许SOCKS5客户端访问虚拟网络。格式：<端口>，例如：1080 [环境变量: ET_SOCKS5=]
      --compression <COMPRESSION>
          使用的压缩算法，支持none、zstd。默认为none [环境变量: ET_COMPRESSION=]
      --bind-device <BIND_DEVICE>
          将连接器套接字绑定到物理设备以避免路由问题。例如：子网代理网段与节点网段冲突，绑定物理设备后，可以正常与该节点通信。
          [环境变量: ET_BIND_DEVICE=] [可选值: true, false]
      --enable-kcp-proxy [<ENABLE_KCP_PROXY>]
          使用KCP代理TCP流，在UDP丢包网络上改善延迟和吞吐量。 [环境变量: ET_ENABLE_KCP_PROXY=] [可选值: true, false]
      --disable-kcp-input [<DISABLE_KCP_INPUT>]
          不允许其他节点使用KCP代理TCP流到该节点。当启用KCP代理的节点访问该节点时，保留原始TCP连接。 [环境变量:
          ET_DISABLE_KCP_INPUT=] [可选值: true, false]
      --enable-quic-proxy [<ENABLE_QUIC_PROXY>]
          使用QUIC代理TCP流，在UDP丢包网络上改善延迟和吞吐量。 [环境变量: ET_ENABLE_QUIC_PROXY=] [可选值: true, false]
      --disable-quic-input [<DISABLE_QUIC_INPUT>]
          不允许其他节点使用QUIC代理TCP流到该节点。当启用QUIC代理的节点访问该节点时，保留原始TCP连接。 [环境变量:
          ET_DISABLE_QUIC_INPUT=] [可选值: true, false]
      --port-forward <PORT_FORWARD>...
          将本地端口转发到虚拟网络中的远程端口。例如：udp://0.0.0.0:12345/10.126.126.1:23456，表示将本地UDP端口12345转发到虚拟网络中的10.126.126.1:23456。可以
          指定多个。 [环境变量: ET_PORT_FORWARD=]
      --accept-dns <ACCEPT_DNS>
          如果为true，启用魔法DNS。使用魔法DNS，您可以使用域名访问其他节点，例如：<主机名>.et.net。魔法DNS会修改您的系统DNS设置，请谨慎启用。 [环境变量:
          ET_ACCEPT_DNS=] [可选值: true, false]
      --tld-dns-zone <TLD_DNS_ZONE>
          指定魔法DNS的顶级域区域。如果未提供，默认为dns_server模块的值（et.net.）。仅在accept_dns为true时使用。 [环境变量: ET_TLD_DNS_ZONE=]
      --private-mode <PRIVATE_MODE>
          如果为true，仅当该节点可以验证外部网络使用相同的网络密钥时，或通过管理员颁发的凭证传播已信任外部凭证节点时，才允许外部网络；否则拒绝不同或缺失的密钥。 [环境变量: ET_PRIVATE_MODE=] [可选值: true, false]
      --foreign-relay-bps-limit <FOREIGN_RELAY_BPS_LIMIT>
          外部网络中继的最大bps限制，默认为无限制。单位：BPS（每秒字节数） [环境变量: ET_FOREIGN_RELAY_BPS_LIMIT=]
      --instance-recv-bps-limit <INSTANCE_RECV_BPS_LIMIT>
          此实例的最大总接收bps限制，默认为无限制。单位：BPS（每秒字节数） [环境变量: ET_INSTANCE_RECV_BPS_LIMIT=]
      --tcp-whitelist [<TCP_WHITELIST>...]
          TCP端口白名单。支持单个端口（80）和范围（8000-9000）
      --udp-whitelist [<UDP_WHITELIST>...]
          UDP端口白名单。支持单个端口（53）和范围（5000-6000）
      --disable-relay-kcp [<DISABLE_RELAY_KCP>]
          如果为true，禁用中继KCP数据包。避免消耗过多带宽。默认为false [环境变量: ET_DISABLE_RELAY_KCP=] [可选值: true, false]
      --disable-relay-quic [<DISABLE_RELAY_QUIC>]
          如果为true，禁用中继QUIC数据包。避免消耗过多带宽。默认为false [环境变量: ET_DISABLE_RELAY_QUIC=] [可选值: true, false]
      --enable-relay-foreign-network-kcp [<ENABLE_RELAY_FOREIGN_NETWORK_KCP>]
          如果为true，允许中继来自外部网络的KCP数据包。默认为false（不转发外部网络KCP数据包） [环境变量: ET_ENABLE_RELAY_FOREIGN_NETWORK_KCP=] [可选值: true, false]
      --enable-relay-foreign-network-quic [<ENABLE_RELAY_FOREIGN_NETWORK_QUIC>]
          如果为true，允许中继来自外部网络的QUIC数据包。默认为false（不转发外部网络QUIC数据包） [环境变量: ET_ENABLE_RELAY_FOREIGN_NETWORK_QUIC=] [可选值: true,
          false]
      --stun-servers [<STUN_SERVERS>...]
          覆盖默认STUN服务器；如果已配置但为空，则不使用STUN服务器 [环境变量: ET_STUN_SERVERS=]
      --stun-servers-v6 [<STUN_SERVERS_V6>...]
          覆盖默认STUN服务器，IPv6；如果已配置但为空，则不使用IPv6 STUN服务器 [环境变量: ET_STUN_SERVERS_V6=]
      --secure-mode [<SECURE_MODE>]
          如果为true，启用安全模式。默认为false [环境变量: ET_SECURE_MODE=] [可选值: true, false]
      --local-private-key <LOCAL_PRIVATE_KEY>
          安全模式的本地私钥。如果未提供，将生成随机密钥 [环境变量: ET_LOCAL_PRIVATE_KEY=]
      --local-public-key <LOCAL_PUBLIC_KEY>
          安全模式的本地公钥。如果未提供，将生成随机密钥，或使用本地私钥派生公钥 [环境变量: ET_LOCAL_PUBLIC_KEY=]
      --credential <CREDENTIAL>
          凭证密钥（base64编码的私钥），用于作为临时节点加入网络而无需network_secret [环境变量: ET_CREDENTIAL=]
      --credential-file <CREDENTIAL_FILE>
          凭证存储文件的路径，用于在重启后持久化生成的凭证（管理员节点） [环境变量: ET_CREDENTIAL_FILE=]
      --console-log-level <CONSOLE_LOG_LEVEL>
          控制台日志级别 [环境变量: ET_CONSOLE_LOG_LEVEL=]
      --file-log-level <FILE_LOG_LEVEL>
          文件日志
      --file-log-dir <FILE_LOG_DIR>
          存储日志文件的目录 [环境变量: ET_FILE_LOG_DIR=]
      --file-log-size <FILE_LOG_SIZE>
          每个日志文件的大小（MB），默认为100MB [环境变量: ET_FILE_LOG_SIZE=]
      --file-log-count <FILE_LOG_COUNT>
          最大日志文件数量，默认为10 [环境变量: ET_FILE_LOG_COUNT=]
  -r, --rpc-portal <RPC_PORTAL>
          用于管理的RPC门户监听地址。0表示随机端口，12345表示监听本地主机的12345端口，0.0.0.0:12345表示监听所有接口的12345端口。默认为0，将首先尝试15888 [环境变量: ET_RPC_PORTAL=]
      --rpc-portal-whitelist <RPC_PORTAL_WHITELIST>
          RPC门户白名单，仅允许这些地址访问RPC门户，例如：127.0.0.1,127.0.0.0/8,::1/128 [环境变量: ET_RPC_PORTAL_WHITELIST=]
      --gen-autocomplete <GEN_AUTOCOMPLETE>
          生成shell自动补全 [可选值: bash, elvish, fish, powershell, zsh, nu]
      --check-config
          在不启动网络的情况下检查配置有效性
      --daemon
          以守护进程模式运行
      --disable-env-parsing
          禁用配置文件中的环境变量解析
  -h, --help
          打印帮助信息
  -V, --version
          打印版本信息


" |sed '{
s/--[a-zA-Z0-9-]*\|-[a-zA-Z0-9-]*/'$($echo ${CYAN_COLOR})'&'$($echo ${RES_COLOR})'/g;
s/<[^>]*>/'$($echo ${MAGENTA_COLOR})'&'$($echo ${RES_COLOR})'/g;
s/\[[^]]*\]/'$($echo ${GREEN_COLOR})'&'$($echo ${RES_COLOR})'/g;
s/【/'$($echo ${ORANGE_COLOR}【)'/g;
s/】/'$($echo 】${RES_COLOR})'/g
s/http[s]\?:\/\/[a-zA-Z0-9.-]\+\(:[0-9]\+\)\?\/\?[a-zA-Z0-9._/-]*/'$($echo ${BLUE_COLOR})'&'$($echo ${RES_COLOR})'/g;
}'

read -n 1
	
}





main_menu
