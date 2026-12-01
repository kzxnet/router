#!/bin/sh

#####使用方法
##1.a在计划任务中添加*/1 * * * * curl http://w.1hc.us.kg/easytier/easytier_install.sh |sh
##  b在ssh终端或者在控制台中运行 curl -L w.1hc.us.kg/easytier/easytier_install.sh |sh
##2在计划任务中，修改你自己的！

log_() {
    logger -t "【运行easytier_install脚本】" "$1"
echo -e "\033[36;1m【$(TZ=UTC-8 date -R +%Y年%m月%d月\ %X)】 : \033[0m\033[35;1m$1 \033[0m"
}

os=`uname -a | tr [A-Z] [a-z]|grep -o wrt`
if [ -z "${os}" ] ; then
user=`whoami`
cron="/etc/storage/cron/crontabs/${user}"
boot_up="/etc/storage/started_script.sh"
easytier_sh="/etc/storage/easytier.sh"
else
user=`id -un`
##openwrt不支持“whoami”命令
cron="/etc/crontabs/${user}"
boot_up="/etc/rc.local"
easytier_sh="/etc/easytier.sh"
fi

test -f "${easytier_sh}" && log_ "easytier.sh脚本更新中" || log_ "easytier.sh脚本安装中"

script_download_ (){
log_ "开始更新最新的脚本"
local script=$1
# 脚本名称
local script_dir=$2
# 移入路径

urls="
https://w.1hc.us.kg/easytier/${script}
http://s4.serv00.com:19213/easytier/${script}
http://liaoh.web3v.vip/${script}
"

# 尝试下载并检查每个URL
for url in ${urls} ;do
    log_ "尝试下载: $url"
    
    # 使用curl下载文件
    if curl --connect-timeout 1 --retry 3 -#ko "/tmp/${script}_tmp" "$url" ; then
        log_ "下载成功: $url"
         [ -x "/tmp/${script}_tmp" ] || chmod +x "/tmp/${script}_tmp"
        # 检查文件的第一行是否包含 #! 字符串
        if head -n 1 /tmp/${script}_tmp | grep -q '^#!'; then
         [ -x "/tmp/${script}_tmp" ] || chmod +x "/tmp/${script}_tmp"
            log_ "文件检查通过，是shell脚本"
            mv -f "/tmp/${script}_tmp" "${script_dir}" && log_ "移入${script_dir}成功"
            rm -f "/tmp/${script}_tmp" && log_ "删除${script}_tmp成功"
            break  # 成功下载并验证后退出循环
        else
            log_ "文件不是shell脚本，尝试下一个地址"
        fi
    else
        log_ "下载失败: $url，尝试下一个地址"
    fi
done

}


script_download_ "easytier.sh" "${easytier_sh}"


test ! -x "${easytier_sh}" && chmod +x "${easytier_sh}"

sed -i '/easytier_install.sh/d' "${cron}"

[ -z "`cat ${cron} | grep 'easytier.sh'`" ] && {
echo "# */1 * * * * ${easytier_sh} -i <虚拟ip> -n <本地网段/24> --network-name <vpn名称> --network-secret <vpn密码> -p tcp://easytier.public.kkrainbow.top:11010 " >> "${cron}" 
log_ "添加到计划任务中"
}

[ -n "${os}" ] && killall crond && log_ "重启计划任务"