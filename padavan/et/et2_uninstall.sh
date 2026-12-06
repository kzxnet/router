#!/bin/sh
#####使用方法
##1.a在计划任务中添加*/1 * * * * curl http://w.1hc.us.kg/easytier/et_install.sh |sh
##  b在ssh终端或者在控制台中运行 curl -L w.1hc.us.kg/easytier/et_install.sh |sh
##2在计划任务中，修改你自己的！！

log_() {
    logger -t "【运行easytier_install脚本】" "$1"
echo -e "\033[36;1m【$(TZ=UTC-8 date -R +%Y年%m月%d月\ %X)】 : \033[0m\033[35;1m$1 \033[0m"
}

os=`uname -a | tr [A-Z] [a-z]|grep -o wrt`
if [ -z "${os}" ] ; then
user=`whoami`
cron="/etc/storage/cron/crontabs/${user}"
boot_up="/etc/storage/started_script.sh"
easytier_sh="/etc/storage/easytier2.sh"
else
user=`id -un`
##openwrt不支持“whoami”命令
cron="/etc/crontabs/${user}"
boot_up="/etc/rc.local"
easytier_sh="/etc/easytier2.sh"
fi

sh ${easytier_sh} 0

rm ${easytier_sh}

rm /tmp/easytier-core

sed -i '/et.sh/d' "${cron}"

[ -n "${os}" ] && killall crond && log_ "重启计划任务"