#!/bin/bash


# 2026-08-27
# EasyTier TOML 配置交互式编辑脚本
# 基于 easytier.toml 配置文件格式


BLUE_COLOR='\e[36m'          # 淡蓝色
CYAN_COLOR='\e[96m'          # 淡青色
YELLO_COLOR='\e[33m'         # 黄色
MAGENTA_COLOR='\e[35m'       # 品红
YELLOW_MAGENTA_COLOR='\e[93;45;7m'        # 黄色背景品红
ORANGE_COLOR='\e[38;5;208m'  # 橙色
PINK_COLOR='\e[38;5;219m'    # 粉色
GREEN_COLOR='\e[32m'         # 绿色
DARK_COLOR='\e[38;5;250m'    # 深色
GREEN_LIGHT_COLOR='\e[92m'   # 绿色-亮
RED_COLOR='\e[31m'           # 红色
RES_COLOR='\e[0m'            # 重置颜色

# 预计算颜色字符串（将 \e 展开为真正的 ESC 字符），避免 sed 中的子 shell 调用
O_c=$(echo -e "${ORANGE_COLOR}") # 橙色
P_c=$(echo -e "${PINK_COLOR}") # 粉色
R_c=$(echo -e "${RES_COLOR}") # 重置颜色
G_c=$(echo -e "${GREEN_COLOR}") # 绿色
C_c=$(echo -e "${CYAN_COLOR}") # 淡青色
M_c=$(echo -e "${MAGENTA_COLOR}") # 品红



echo="echo -e "

SCRIPT_DIR=$(cd $(dirname $0); pwd)

FILE=$1


# ============================================================
# TOML 配置读取与规范化
# ============================================================

# 读取原始 TOML 配置文件
if [ -z "$FILE" ] ;then

[ -f "${SCRIPT_DIR}/easytier.toml" ] || SCRIPT_DIR="/tmp/easytier_config"

raw_conf=$(cat "${SCRIPT_DIR}/easytier.toml" 2>/dev/null)

else

raw_conf=$(cat $FILE 2>/dev/null)

fi

# 规范化 TOML：将单行数组转换为多行数组格式，便于编辑
conf=$(echo "$raw_conf" | awk '
# 匹配单行数组: key = ["item1", "item2", ...]
/^[a-z0-9_]+ = \[.*\]/ {
    key = $1
    # 提取数组内容 ([...] 之间的部分)
    line = $0
    sub("^"key" = [[]", "", line)   # 去掉 "key = ["
    sub(/].*$/, "", line)           # 去掉末尾 "]"
    
    print key " = ["
    # 按双引号分割，偶数项即为数组值（避免逗号误分割含逗号的值）
    n = split(line, items, "\"")
    for (i = 1; i <= n; i++) {
        gsub(/^[[:space:]]+|[[:space:]]+$/, "", items[i])
        if (i % 2 == 0 && items[i] != "") {
            print "  \"" items[i] "\","
        }
    }
    print "]"
    next
}
# 其他行原样输出
{ print }
')

CHANGED=""

# ============================================================
# 工具函数
# ============================================================

check_read_ei() {
    # 使用read的help信息检查是否支持-e和-i参数
    if (help read 2>/dev/null | grep -q -- '-e') && (help read 2>/dev/null | grep -q -- '-i'); then
        return 0
    else
        return 1
    fi
}

# 带默认值的read函数封装
read_with_default() {
    local prompt="$1"
    local default_value="$2"
    local var_name="$3"
    
    if check_read_ei; then
        read -e -i "$default_value" -p "$prompt" "$var_name"
    else
        read -p "$prompt [$default_value]: " "$var_name"
    fi
}

# ============================================================
# TOML 解析函数
# ============================================================

# 获取 TOML 标量值（字符串/数字/布尔）
# 用法: toml_get <key>
toml_get() {
    local a=$1
    echo "$conf" | awk -v k="$a" '
    $0 ~ "^"k" *= *" {
        val = $0
        sub("^"k" *= *", "", val)
        sub(/[[:space:]]*#.*$/, "", val)
        gsub(/^[[:space:]]+|[[:space:]]+$/, "", val)
        gsub(/^"|"$/, "", val)
        print val
        exit
    }'
}

# 获取 TOML 数组项列表
# 用法: toml_get_array <key>
toml_get_array() {
    local a=$1
    echo "$conf" | awk -v k="$a" '
    $0 ~ "^"k" *= *\\[" {
        found = 1
        next
    }
    found && /^\]/ { found = 0; next }
    found {
        # 提取数组项，去掉前导空格、尾随逗号、引号和行内注释
        line = $0
        sub(/[[:space:]]*#.*$/, "", line)
        gsub(/^[[:space:]]+/, "", line)
        gsub(/,[[:space:]]*$/, "", line)
        gsub(/^"|"$/, "", line)
        if (line != "") print line
    }
    '
}

# 获取 TOML 数组原始行（含注释标记）
# 用法: toml_get_array_raw <key>
toml_get_array_raw() {
    local a=$1
    echo "$conf" | awk -v k="$a" '
    $0 ~ "^"k" *= *\\[" {
        found = 1
        next
    }
    found && /^\]/ { found = 0; next }
    found { print $0 }
    '
}

# ============================================================
# 数组表（Array of Tables）解析函数
# 用于 [[peer]]、[[proxy_network]]、[[port_forward]]
# ============================================================

# 获取数组表项列表（返回每个表项的起始行号）
# 用法: toml_get_aot_blocks <table_name>
toml_get_aot_blocks() {
    local a=$1
    echo "$conf" | awk -v k="$a" '
    $0 ~ "^\\[\\["k"\\]\\]" {
        print NR
    }
    '
}

# 获取数组表项总数
# 用法: toml_get_aot_count <table_name>
toml_get_aot_count() {
    local a=$1
    echo "$conf" | awk -v k="$a" '
    $0 ~ "^\\[\\["k"\\]\\]" { count++ }
    END { print count+0 }
    '
}

# 获取数组表项的原始内容（第N个表项的所有行）
# 用法: toml_get_aot_entry_raw <table_name> <index>
toml_get_aot_entry_raw() {
    local a=$1
    local idx=$2
    echo "$conf" | awk -v k="$a" -v n="$idx" '
    $0 ~ "^\\[\\["k"\\]\\]" {
        count++
        if (count == n) {
            print
            in_block = 1
            next
        }
        if (count > n) { in_block = 0 }
    }
    in_block {
        if ($0 ~ "^\\[\\[" || $0 ~ "^\\[" ) {
            in_block = 0
            next
        }
        print
    }
    '
}

# 获取数组表项中某个键的值
# 用法: toml_get_aot_val <table_name> <index> <key>
toml_get_aot_val() {
    local a=$1
    local idx=$2
    local key=$3
    toml_get_aot_entry_raw "$a" "$idx" | awk -v k="$key" '
    $0 ~ "^"k" *= *" {
        val = $0
        sub("^"k" *= *", "", val)
        sub(/[[:space:]]*#.*$/, "", val)
        gsub(/^[[:space:]]+|[[:space:]]+$/, "", val)
        gsub(/^"|"$/, "", val)
        print val
        exit
    }
    '
}

# ============================================================
# 显示函数
# ============================================================

# 显示单个标量值
S_() {
    local a=$1
    local b
    b=$(toml_get "$a")
    $echo "$YELLO_COLOR$b$RES_COLOR"
}

# 显示多行数据（用于布尔值等）
M_() {
    local a=$1
    local c
    c=$(echo "$conf" | awk -v k="$a" '$0 ~ "^"k" *= *" {print $0}')
    echo "$c" | while IFS= read -r line; do
        ll=$(echo "$line" | awk '{print $3,$4,$5,$6,$7}')
        if [ -z "$(echo "$line" | grep -- '^#')" ]; then
            e="${YELLO_COLOR}✓"
        else
            e="${DARK_COLOR}✗"
        fi
        [ -n "$c" ] && $echo "\t  ${e}  ${ll}${RES_COLOR}"
    done
}

# 显示数组项列表（主菜单用，简洁格式，每项一行）
M_1() {
    local a=$1
    local items=$(toml_get_array "$a")
    if [ -z "$items" ]; then
        $echo "${DARK_COLOR}(无)${RES_COLOR}"
        return
    fi
    echo "$items" | while IFS= read -r item; do
        $echo "\t${PINK_COLOR}${item}${RES_COLOR}"
    done
}

# 显示勾/叉（配置项是否存在）
SC_() {
    local SC=$1
    local Sc
    Sc=$(echo "$conf" | grep -- "^$SC *= *")
    if [ -n "$Sc" ]; then
        # 检查是否被注释
        if echo "$Sc" | grep -q '^#'; then
            S=" ${DARK_COLOR}"
        else
            S="${GREEN_LIGHT_COLOR}✓"
        fi
    else
        S=" ${DARK_COLOR}"
    fi
    $echo "$S"
}

# 显示数组表项列表（主菜单用，简洁格式）
# 用法: M_AOT_ <table_name> <display_format>
# display_format: "peer" | "proxy_network" | "port_forward"
M_AOT_() {
    local a=$1
    local fmt=$2
    local count=$(toml_get_aot_count "$a")
    local i=1
    
    if [ "$count" -eq 0 ]; then
        $echo "${DARK_COLOR}(无)${RES_COLOR}"
        return
    fi
    while [ "$i" -le "$count" ]; do
        case $fmt in
            peer)
                $echo "\t${PINK_COLOR}$(toml_get_aot_val "$a" "$i" "uri")${RES_COLOR}"
                ;;
            proxy_network)
                local cidr=$(toml_get_aot_val "$a" "$i" "cidr")
                local mapped_cidr=$(toml_get_aot_val "$a" "$i" "mapped_cidr")
                if [ -n "$mapped_cidr" ]; then
                    $echo "\t${PINK_COLOR}${cidr}->${mapped_cidr}${RES_COLOR}"
                else
                    $echo "\t${PINK_COLOR}${cidr}${RES_COLOR}"
                fi
                ;;
            port_forward)
                local bind_addr=$(toml_get_aot_val "$a" "$i" "bind_addr")
                local dst_addr=$(toml_get_aot_val "$a" "$i" "dst_addr")
                local proto=$(toml_get_aot_val "$a" "$i" "proto")
                $echo "\t${PINK_COLOR}${proto}://${bind_addr} -> ${dst_addr}${RES_COLOR}"
                ;;
            acl_declare)
                $echo "\t${PINK_COLOR}$(toml_get_aot_val "$a" "$i" "group_name")${RES_COLOR}"
                ;;
            acl_chain)
                $echo "\t${PINK_COLOR}$(toml_get_aot_val "$a" "$i" "name")${RES_COLOR}"
                ;;
            acl_rule)
                $echo "\t${PINK_COLOR}$(toml_get_aot_val "$a" "$i" "name")${RES_COLOR}"
                ;;
        esac
        i=$((i+1))
    done
}

# 显示数组表项列表（编辑子菜单用，带序号）
# 用法: M_AOT_EDIT_ <table_name> <display_format>
M_AOT_EDIT_() {
    local a=$1
    local fmt=$2
    local count=$(toml_get_aot_count "$a")
    local i=1
    
    $echo
    $echo "-------------------"
    if [ "$count" -eq 0 ]; then
        $echo "${DARK_COLOR}  (无)${RES_COLOR}"
    fi
    while [ "$i" -le "$count" ]; do
        case $fmt in
            peer)
                $echo "${ORANGE_COLOR}【 $i 】 ${PINK_COLOR}$(toml_get_aot_val "$a" "$i" "uri")${RES_COLOR}"
                ;;
            proxy_network)
                local cidr=$(toml_get_aot_val "$a" "$i" "cidr")
                local mapped_cidr=$(toml_get_aot_val "$a" "$i" "mapped_cidr")
                if [ -n "$mapped_cidr" ]; then
                    $echo "${ORANGE_COLOR}【 $i 】 ${PINK_COLOR}${cidr}->${mapped_cidr}${RES_COLOR}"
                else
                    $echo "${ORANGE_COLOR}【 $i 】 ${PINK_COLOR}${cidr}${RES_COLOR}"
                fi
                ;;
            port_forward)
                local bind_addr=$(toml_get_aot_val "$a" "$i" "bind_addr")
                local dst_addr=$(toml_get_aot_val "$a" "$i" "dst_addr")
                local proto=$(toml_get_aot_val "$a" "$i" "proto")
                $echo "${ORANGE_COLOR}【 $i 】 ${PINK_COLOR}${proto}://${bind_addr} -> ${dst_addr}${RES_COLOR}"
                ;;
            acl_declare)
                $echo "${ORANGE_COLOR}【 $i 】 ${PINK_COLOR}$(toml_get_aot_val "$a" "$i" "group_name")${RES_COLOR}"
                ;;
            acl_chain)
                $echo "${ORANGE_COLOR}【 $i 】 ${PINK_COLOR}$(toml_get_aot_val "$a" "$i" "name")${RES_COLOR}"
                ;;
            acl_rule)
                $echo "${ORANGE_COLOR}【 $i 】 ${PINK_COLOR}$(toml_get_aot_val "$a" "$i" "name")${RES_COLOR}"
                ;;
        esac
        i=$((i+1))
    done
    $echo "-------------------"
}

# ============================================================
# 交互式输入函数
# ============================================================

# 端口转发输入
input_() {
    local custom=$3
    local list="$2"
    local title=$1
    local choice
    while true; do
        clear

        i=0
        echo "$list" | while IFS= read -r line; do
            i=$(($i+1))
            $echo "${ORANGE_COLOR}【 $i 】 ${PINK_COLOR}${line}${RES_COLOR}"| sed 's/\#/'${G_c}'&/g'
            $echo
        done
        $echo "${ORANGE_COLOR}【 0 】 ${PINK_COLOR}自定义${title}:${RES_COLOR}"
        count=$(echo "$list" | sed -n '$=')   
        read -n 2 -p "请输入选择:" choice
        case $choice in
            0) 
                read_with_default "请输入自定义${title}:" "$custom" custom
                break
                ;;
            *[!0-9]*) 
                $echo "${RED_COLOR}输入了字符有误，请输入数字！${RES_COLOR}"
                read -n 1 
                continue
                ;;
            *)
                if [ "$choice" -ge 1 ] && [ "$choice" -le "$count" ]; then
                    value="$(echo "$list" |awk '{print $1}' | sed -n "$choice p")"
                    break
                else
                    $echo "${RED_COLOR}错误：请输入 0-$count 之间的数字${RES_COLOR}"
                    read -n 1 
                fi
                ;;
        esac
    done
    shuju="$value"

}


listener_() {
    local value=$1
    local choice
    while true; do
        clear
        listeners='tcp://0.0.0.0:11010
udp://0.0.0.0:11011
wg://0.0.0.0:11012
ws://0.0.0.0:11013
wss://0.0.0.0:11014
quic://0.0.0.0:11015
faketcp://0.0.0.0:11016
http://0.0.0.0:11017
https://0.0.0.0:11018
txt://0.0.0.0
srv://0.0.0.0'
        i=0
        echo "$listeners" | while IFS= read -r line; do
            i=$(($i+1))
            $echo "${ORANGE_COLOR}【 $i 】 ${PINK_COLOR}${line}${RES_COLOR}"| sed 's/\#/'${G_c}'&/g'
            $echo
        done
        $echo "${ORANGE_COLOR}【 0 】 ${PINK_COLOR}自定义监听地址${RES_COLOR}"
        count=$(echo "$listeners" | sed -n '$=')   
        read -n 2 -p "请输入选择:" choice
        case $choice in
            0) 
                read_with_default "请输入自定义(支持 quic:// tcp:// wss:// dynamic://)监听地址:" "$value" value
                break
                ;;
            *[!0-9]*) 
                $echo "${RED_COLOR}输入了字符有误，请输入数字！${RES_COLOR}"
                read -n 1 
                continue
                ;;
            *)
                if [ "$choice" -ge 1 ] && [ "$choice" -le "$count" ]; then
                    value="$(echo "$listeners" |awk '{print $1}' | sed -n "$choice p")"
                    break
                else
                    $echo "${RED_COLOR}错误：请输入 0-$count 之间的数字${RES_COLOR}"
                    read -n 1 
                fi
                ;;
        esac
    done
    shuju="$value"

}




port_forward_input_() {
    local bind_addr=$1
    local dst_addr=$2
    local proto=$3
    local cho
    
    # 刷新 stdin 缓冲区
    local discard
    read -r -t 0.01 discard 2>/dev/null
    
    while true; do
        clear
        $echo "

【 1 】 协议（tcp/udp）:$proto

【 2 】 绑定地址:$bind_addr

【 3 】 目标地址:$dst_addr

【 4 】 自定义输入

【 0 】 退出
${RES_COLOR}"|sed "s/【/${O_c}【${R_c}/g; s/】/${O_c}】${R_c}/g"
        read -n 1 -p "请输入选择:" cho
        $echo
        case $cho in
            1)
                while true; do
                    $echo "
【 1 】 TCP协议
【 2 】 UDP协议
"
                    read -n 1 -p "请输入选择:" cho1
                    $echo
                    case $cho1 in
                        1) proto="tcp"; break ;;
                        2) proto="udp"; break ;;
                        *)
                            $echo "${RED_COLOR}输入有误，请输入数字！${RES_COLOR}"
                            read -r -t 0.01 discard 2>/dev/null
                            read -n 1 
                            ;;
                    esac
                done
                ;;
            2)
                read -r -t 0.01 discard 2>/dev/null
                read_with_default "请输入绑定地址（如 0.0.0.0:80）:" "$bind_addr" bind_addr
                ;;
            3)
                read -r -t 0.01 discard 2>/dev/null
                read_with_default "请输入目标地址（如 10.1.0.10:81）:" "$dst_addr" dst_addr
                ;;
            4)
                read -r -t 0.01 discard 2>/dev/null
                read_with_default "自定义输入（格式: proto://bind_addr-dst_addr）:" "$proto://${bind_addr}-${dst_addr}" value
                proto="${value%%://*}"
                rest="${value#*://}"
                bind_addr="${rest%%-*}"
                dst_addr="${rest#*-}"
                shuju_proto="$proto"
                shuju_bind="$bind_addr"
                shuju_dst="$dst_addr"
                return
                ;;
            0|"")
                shuju_proto="$proto"
                shuju_bind="$bind_addr"
                shuju_dst="$dst_addr"
                return
                ;;
        esac
    done
    shuju_proto="$proto"
    shuju_bind="$bind_addr"
    shuju_dst="$dst_addr"
}

# 代理子网输入
proxy_network_input_() {
    local cidr=$1
    local mapped_cidr=$2
    local cho
    
    # 刷新 stdin 缓冲区
    local discard
    read -r -t 0.01 discard 2>/dev/null
    
    while true; do
        clear
        $echo "

【 1 】 代理子网 CIDR:$cidr

【 2 】 映射 CIDR（可选）:$mapped_cidr

【 3 】 自定义输入

【 0 】 退出
${RES_COLOR}"|sed "s/【/${O_c}【${R_c}/g; s/】/${O_c}】${R_c}/g"
        read -n 1 -p "请输入选择:" cho
        $echo
        case $cho in
            1)
                read -r -t 0.01 discard 2>/dev/null
                read_with_default "请输入代理子网 CIDR（如 192.168.1.0/24）:" "$cidr" cidr
                ;;
            2)
                read -r -t 0.01 discard 2>/dev/null
                read_with_default "请输入映射 CIDR（如 10.0.1.0/24，留空表示不映射）:" "$mapped_cidr" mapped_cidr
                ;;
            3)
                read -r -t 0.01 discard 2>/dev/null
                read_with_default "自定义输入（格式: cidr,mapped_cidr）:" "${cidr},${mapped_cidr}" value
                cidr="${value%%,*}"
                mapped_cidr="${value#*,}"
                [ "$mapped_cidr" = "$cidr" ] && mapped_cidr=""
                shuju_cidr="$cidr"
                shuju_mapped="$mapped_cidr"
                return
                ;;
            0|"")
                shuju_cidr="$cidr"
                shuju_mapped="$mapped_cidr"
                return
                ;;
        esac
    done
    shuju_cidr="$cidr"
    shuju_mapped="$mapped_cidr"
}

# 对等节点输入
peer_input_() {
    local uri=$1
    local cho
    
    # 刷新 stdin 缓冲区
    local discard
    read -r -t 0.01 discard 2>/dev/null
    
    while true; do
        clear
        $echo "

【 1 】 选择社区公共节点:$uri

【 2 】 自定义输入

【 0 】 退出
${RES_COLOR}"|sed "s/【/${O_c}【${R_c}/g; s/】/${O_c}】${R_c}/g"
        read -n 1 -p "请输入选择:" cho
        $echo
        case $cho in
            1)
            list='tcp://225284.xyz:11010 # 海波：上海电信 / 可中转
https://et-public.lctn.site/ # 凉城听暖：云南联通 / 可中转
tcp://183.230.36.171:11010 # Just the Two of Us：重庆移动跨网专线 / 可中转
tcp://easytier.weiai.org.cn:11010 # 为爱，唯爱：厦门电信 / 可中转
txt://net.qicwken.top #  Qicwken：南昌电信家宽 / 可中转
udp://et.basd1.de:11010 # 宇智波.希：枣庄BGP / 可中转
wss://et.chinokou.cn # ChinoKou：edgeone / 可中转
udp://us01.225284.xyz:11010 # 海波：美国 / 可中转
tcp://107.172.5.203:11010 #  罐头：美国 / 可中转
wss://et.南梁.com # 林然：CF / 可中转'
                read -r -t 0.01 discard 2>/dev/null
                # read_with_default "请输入对等节点 URI（如 tcp://et.example.com:11010）:" "$uri" uri
                input_ "社区公共节点" "$list" "$uri"
                uri="$shuju"
                return
                ;;
            2)
                read -r -t 0.01 discard 2>/dev/null
                read_with_default "自定义输入:" "$uri" value
                uri="$value"
                shuju="$uri"
                return
                ;;
            0|"")
                shuju="$uri"
                return
                ;;
        esac
    done
    shuju="$uri"
}

# ACL 组声明输入
acl_declare_input_() {
    local group_name=$1
    local group_secret=$2
    local cho
    local discard
    read -r -t 0.01 discard 2>/dev/null
    
    while true; do
        clear
        $echo "

【 1 】 组名称 (group_name):$group_name

【 2 】 组密钥 (group_secret):$group_secret

【 0 】 退出
${RES_COLOR}"|sed "s/【/${O_c}【${R_c}/g; s/】/${O_c}】${R_c}/g"
        read -n 1 -p "请输入选择:" cho
        $echo
        case $cho in
            1)
                read -r -t 0.01 discard 2>/dev/null
                read_with_default "请输入组名称:" "$group_name" group_name
                ;;
            2)
                read -r -t 0.01 discard 2>/dev/null
                read_with_default "请输入组密钥:" "$group_secret" group_secret
                ;;
            0|"")
                shuju_name="$group_name"
                shuju_secret="$group_secret"
                return
                ;;
        esac
    done
    shuju_name="$group_name"
    shuju_secret="$group_secret"
}

# ACL 规则链输入
acl_chain_input_() {
    local name=$1
    local chain_type=$2
    local enabled=$3
    local default_action=$4
    local description=$5
    local cho
    local discard
    read -r -t 0.01 discard 2>/dev/null
    
    while true; do
        clear
        $echo "

【 1 】 链名称 (name):$name

【 2 】 链类型 (chain_type, 1=黑名单 2=白名单):$chain_type

【 3 】 启用 (enabled):$enabled

【 4 】 默认动作 (default_action, 1=允许 2=拒绝):$default_action

【 5 】 描述 (description):$description

【 0 】 退出
${RES_COLOR}"|sed "s/【/${O_c}【${R_c}/g; s/】/${O_c}】${R_c}/g"
        read -n 1 -p "请输入选择:" cho
        $echo
        case $cho in
            1)
                read -r -t 0.01 discard 2>/dev/null
                read_with_default "请输入链名称:" "$name" name
                ;;
            2)
                read -r -t 0.01 discard 2>/dev/null
                read_with_default "请输入链类型 (1=黑名单, 2=白名单):" "$chain_type" chain_type
                ;;
            3)
                if [ "$enabled" = "true" ]; then enabled="false"; else enabled="true"; fi
                $echo "已切换 enabled 为: $enabled"
                read -n 1
                ;;
            4)
                read -r -t 0.01 discard 2>/dev/null
                read_with_default "请输入默认动作 (1=允许, 2=拒绝):" "$default_action" default_action
                ;;
            5)
                read -r -t 0.01 discard 2>/dev/null
                read_with_default "请输入描述:" "$description" description
                ;;
            0|"")
                shuju_chain_name="$name"
                shuju_chain_type="$chain_type"
                shuju_chain_enabled="$enabled"
                shuju_chain_default_action="$default_action"
                shuju_chain_description="$description"
                return
                ;;
        esac
    done
    shuju_chain_name="$name"
    shuju_chain_type="$chain_type"
    shuju_chain_enabled="$enabled"
    shuju_chain_default_action="$default_action"
    shuju_chain_description="$description"
}

# ACL 规则输入
acl_rule_input_() {
    local name=$1
    local priority=$2
    local action=$3
    local source_groups=$4
    local protocol=$5
    local ports=$6
    local enabled=$7
    local cho
    local discard
    read -r -t 0.01 discard 2>/dev/null
    
    while true; do
        clear
        $echo "

【 1 】 规则名称 (name):$name

【 2 】 优先级 (priority):$priority

【 3 】 动作 (action, 1=允许 2=拒绝):$action

【 4 】 源组 (source_groups, 逗号分隔):$source_groups

【 5 】 协议 (protocol, 1=TCP 2=UDP 3=ICMP):$protocol

【 6 】 端口 (ports, 逗号分隔):$ports

【 7 】 启用 (enabled):$enabled

【 0 】 退出
${RES_COLOR}"|sed "s/【/${O_c}【${R_c}/g; s/】/${O_c}】${R_c}/g"
        read -n 1 -p "请输入选择:" cho
        $echo
        case $cho in
            1)
                read -r -t 0.01 discard 2>/dev/null
                read_with_default "请输入规则名称:" "$name" name
                ;;
            2)
                read -r -t 0.01 discard 2>/dev/null
                read_with_default "请输入优先级 (数字越大越优先):" "$priority" priority
                ;;
            3)
                read -r -t 0.01 discard 2>/dev/null
                read_with_default "请输入动作 (1=允许, 2=拒绝):" "$action" action
                ;;
            4)
                read -r -t 0.01 discard 2>/dev/null
                read_with_default "请输入源组名 (逗号分隔):" "$source_groups" source_groups
                ;;
            5)
                read -r -t 0.01 discard 2>/dev/null
                read_with_default "请输入协议 (1=TCP, 2=UDP, 3=ICMP):" "$protocol" protocol
                ;;
            6)
                read -r -t 0.01 discard 2>/dev/null
                read_with_default "请输入端口 (逗号分隔，如 3389,443):" "$ports" ports
                ;;
            7)
                if [ "$enabled" = "true" ]; then enabled="false"; else enabled="true"; fi
                $echo "已切换 enabled 为: $enabled"
                read -n 1
                ;;
            0|"")
                shuju_rule_name="$name"
                shuju_rule_priority="$priority"
                shuju_rule_action="$action"
                shuju_rule_source_groups="$source_groups"
                shuju_rule_protocol="$protocol"
                shuju_rule_ports="$ports"
                shuju_rule_enabled="$enabled"
                return
                ;;
        esac
    done
    shuju_rule_name="$name"
    shuju_rule_priority="$priority"
    shuju_rule_action="$action"
    shuju_rule_source_groups="$source_groups"
    shuju_rule_protocol="$protocol"
    shuju_rule_ports="$ports"
    shuju_rule_enabled="$enabled"
}


# ============================================================
# 数组表（Array of Tables）编辑函数
# ============================================================

# 添加数组表项
add_aot_item_() {
    local a=$1
    local fmt=$2
    
    # 刷新 stdin 缓冲区（清除 read -n 1 残留的换行符）
    local discard
    read -r -t 0.01 discard 2>/dev/null
    
    case $fmt in
        peer)
            shuju=""
            peer_input_ "tcp://"
            [ -z "$shuju" ] && return
            conf=$(echo "$conf" | awk -v k="$a" -v uri="$shuju" '
            { print }
            END {
                print ""
                print "[[peer]]"
                print "uri = \"" uri "\""
            }
            ')
            ;;
        proxy_network)
            shuju_cidr=""
            proxy_network_input_ "192.168.1.0/24" ""
            [ -z "$shuju_cidr" ] && return
            conf=$(echo "$conf" | awk -v k="$a" -v cidr="$shuju_cidr" -v mapped="$shuju_mapped" '
            { print }
            END {
                print ""
                print "[[proxy_network]]"
                print "cidr = \"" cidr "\""
                if (mapped != "") print "mapped_cidr = \"" mapped "\""
            }
            ')
            ;;
        port_forward)
            shuju_proto=""
            port_forward_input_ "0.0.0.0:80" "10.1.0.10:81" "tcp"
            [ -z "$shuju_proto" ] && return
            conf=$(echo "$conf" | awk -v k="$a" -v bind="$shuju_bind" -v dst="$shuju_dst" -v proto="$shuju_proto" '
            { print }
            END {
                print ""
                print "[[port_forward]]"
                print "bind_addr = \"" bind "\""
                print "dst_addr = \"" dst "\""
                print "proto = \"" proto "\""
            }
            ')
            ;;
        acl_declare)
            shuju_name=""
            acl_declare_input_ "" ""
            [ -z "$shuju_name" ] && return
            conf=$(echo "$conf" | awk -v k="$a" -v gname="$shuju_name" -v gsecret="$shuju_secret" '
            { print }
            END {
                print ""
                print "[[acl.acl_v1.group.declares]]"
                print "group_name = \"" gname "\""
                print "group_secret = \"" gsecret "\""
            }
            ')
            ;;
        acl_chain)
            shuju_chain_name=""
            acl_chain_input_ "" "1" "true" "1" ""
            [ -z "$shuju_chain_name" ] && return
            conf=$(echo "$conf" | awk -v k="$a" -v name="$shuju_chain_name" -v ctype="$shuju_chain_type" -v enabled="$shuju_chain_enabled" -v daction="$shuju_chain_default_action" -v desc="$shuju_chain_description" '
            { print }
            END {
                print ""
                print "[[acl.acl_v1.chains]]"
                print "name = \"" name "\""
                if (ctype == "1") print "chain_type = \"blacklist\""
                else if (ctype == "2") print "chain_type = \"whitelist\""
                print "enabled = " enabled
                if (daction == "1") print "default_action = \"allow\""
                else if (daction == "2") print "default_action = \"deny\""
                if (desc != "") print "description = \"" desc "\""
            }
            ')
            ;;
        acl_rule)
            shuju_rule_name=""
            acl_rule_input_ "" "100" "1" "" "1" "" "true"
            [ -z "$shuju_rule_name" ] && return
            conf=$(echo "$conf" | awk -v k="$a" -v name="$shuju_rule_name" -v priority="$shuju_rule_priority" -v action="$shuju_rule_action" -v groups="$shuju_rule_source_groups" -v proto="$shuju_rule_protocol" -v ports="$shuju_rule_ports" -v enabled="$shuju_rule_enabled" '
            function print_groups(str) {
                if (str == "") return
                n = split(str, arr, ",")
                printf "source_groups = ["
                first = 1
                for (i = 1; i <= n; i++) {
                    gsub(/^[[:space:]]+|[[:space:]]+$/, "", arr[i])
                    if (arr[i] != "") {
                        if (!first) printf ", "
                        printf "\"" arr[i] "\""
                        first = 0
                    }
                }
                print "]"
            }
            function print_ports(str) {
                if (str == "") return
                n = split(str, arr, ",")
                printf "ports = ["
                first = 1
                for (i = 1; i <= n; i++) {
                    gsub(/^[[:space:]]+|[[:space:]]+$/, "", arr[i])
                    if (arr[i] != "") {
                        if (!first) printf ", "
                        printf "\"" arr[i] "\""
                        first = 0
                    }
                }
                print "]"
            }
            { print }
            END {
                print ""
                print "[[acl.acl_v1.chains.rules]]"
                print "name = \"" name "\""
                if (priority != "") print "priority = " priority
                if (action == "1") print "action = \"allow\""
                else if (action == "2") print "action = \"deny\""
                print_groups(groups)
                if (proto == "1") print "protocol = \"tcp\""
                else if (proto == "2") print "protocol = \"udp\""
                else if (proto == "3") print "protocol = \"icmp\""
                print_ports(ports)
                print "enabled = " enabled
            }
            ')
            ;;
    esac
}

# 修改数组表项
modify_aot_item_() {
    local a=$1
    local fmt=$2
    local choice count
    
    while true; do
        clear
        M_AOT_EDIT_ "$a" "$fmt"
        count=$(toml_get_aot_count "$a")
        
        if [ "$count" -eq 0 ]; then
            $echo "${RED_COLOR}没有可修改的项${RES_COLOR}"
            read -n 1
            break
        fi
        
        read -n 1 -p "选择要修改对应的$($echo "${ORANGE_COLOR}【序号】${RES_COLOR}")（1-$count），按回车返回" choice
        $echo
        
        case $choice in
            "")
                break
                ;;
            *[!0-9]*)
                $echo "${RED_COLOR}输入了字符有误，请输入数字！${RES_COLOR}"
                read -n 1
                ;;
            *)
                if [ "$choice" -ge 1 ] && [ "$choice" -le "$count" ]; then
                    case $fmt in
                        peer)
                            local old_uri=$(toml_get_aot_val "$a" "$choice" "uri")
                            shuju=""
                            peer_input_ "$old_uri"
                            [ -z "$shuju" ] && continue
                            conf=$(echo "$conf" | awk -v k="$a" -v n="$choice" -v new_uri="$shuju" '
                            BEGIN { count = 0; in_block = 0; target_block = 0 }
                            $0 ~ "^\\[\\["k"\\]\\]" {
                                count++
                                if (count == n) {
                                    in_block = 1
                                    target_block = 1
                                    print
                                    next
                                }
                                if (count > n) in_block = 0
                            }
                            in_block && target_block {
                                if ($0 ~ "^uri *= *") {
                                    print "uri = \"" new_uri "\""
                                    next
                                }
                                if ($0 ~ "^\\[\\[" || $0 ~ "^\\[") {
                                    in_block = 0
                                    target_block = 0
                                }
                            }
                            { print }
                            ')
                            ;;
                        proxy_network)
                            local old_cidr=$(toml_get_aot_val "$a" "$choice" "cidr")
                            local old_mapped=$(toml_get_aot_val "$a" "$choice" "mapped_cidr")
                            shuju_cidr=""
                            proxy_network_input_ "$old_cidr" "$old_mapped"
                            [ -z "$shuju_cidr" ] && continue
                            conf=$(echo "$conf" | awk -v k="$a" -v n="$choice" -v cidr="$shuju_cidr" -v mapped="$shuju_mapped" '
                            BEGIN { count = 0; in_block = 0; target_block = 0; cidr_done = 0; mapped_done = 0 }
                            $0 ~ "^\\[\\["k"\\]\\]" {
                                count++
                                if (count == n) {
                                    in_block = 1
                                    target_block = 1
                                    print
                                    cidr_done = 0
                                    mapped_done = 0
                                    next
                                }
                                if (count > n) in_block = 0
                            }
                            in_block && target_block {
                                if ($0 ~ "^cidr *= *") {
                                    print "cidr = \"" cidr "\""
                                    cidr_done = 1
                                    next
                                }
                                if ($0 ~ "^mapped_cidr *= *") {
                                    if (mapped != "") {
                                        print "mapped_cidr = \"" mapped "\""
                                    }
                                    mapped_done = 1
                                    next
                                }
                                if ($0 ~ "^\\[\\[" || $0 ~ "^\\[") {
                                    if (!cidr_done) print "cidr = \"" cidr "\""
                                    if (!mapped_done && mapped != "") print "mapped_cidr = \"" mapped "\""
                                    in_block = 0
                                    target_block = 0
                                }
                            }
                            { print }
                            END {
                                if (target_block) {
                                    if (!cidr_done) print "cidr = \"" cidr "\""
                                    if (!mapped_done && mapped != "") print "mapped_cidr = \"" mapped "\""
                                }
                            }
                            ')
                            ;;
                        port_forward)
                            local old_bind=$(toml_get_aot_val "$a" "$choice" "bind_addr")
                            local old_dst=$(toml_get_aot_val "$a" "$choice" "dst_addr")
                            local old_proto=$(toml_get_aot_val "$a" "$choice" "proto")
                            shuju_proto=""
                            port_forward_input_ "$old_bind" "$old_dst" "$old_proto"
                            [ -z "$shuju_proto" ] && continue
                            conf=$(echo "$conf" | awk -v k="$a" -v n="$choice" -v bind="$shuju_bind" -v dst="$shuju_dst" -v proto="$shuju_proto" '
                            BEGIN { count = 0; in_block = 0; target_block = 0; bind_done = 0; dst_done = 0; proto_done = 0 }
                            $0 ~ "^\\[\\["k"\\]\\]" {
                                cou++
                                if (count == n) {
                                    in_block = 1
                                    target_block = 1
                                    print
                                    bind_done = 0
                                    dst_done = 0
                                    proto_done = 0
                                    next
                                }
                                if (count > n) in_block = 0
                            }
                            in_block && target_block {
                                if ($0 ~ "^bind_addr *= *") { print "bind_addr = \"" bind "\""; bind_done = 1; next }
                                if ($0 ~ "^dst_addr *= *") { print "dst_addr = \"" dst "\""; dst_done = 1; next }
                                if ($0 ~ "^proto *= *") { print "proto = \"" proto "\""; proto_done = 1; next }
                                if ($0 ~ "^\\[\\[" || $0 ~ "^\\[") {
                                    if (!bind_done) print "bind_addr = \"" bind "\""
                                    if (!dst_done) print "dst_addr = \"" dst "\""
                                    if (!proto_done) print "proto = \"" proto "\""
                                    in_block = 0
                                    target_block = 0
                                }
                            }
                            { print }
                            END {
                                if (target_block) {
                                    if (!bind_done) print "bind_addr = \"" bind "\""
                                    if (!dst_done) print "dst_addr = \"" dst "\""
                                    if (!proto_done) print "proto = \"" proto "\""
                                }
                            }
                            ')
                            ;;
                        acl_declare)
                            local old_name=$(toml_get_aot_val "$a" "$choice" "group_name")
                            local old_secret=$(toml_get_aot_val "$a" "$choice" "group_secret")
                            shuju_name=""
                            acl_declare_input_ "$old_name" "$old_secret"
                            [ -z "$shuju_name" ] && continue
                            conf=$(echo "$conf" | awk -v k="$a" -v n="$choice" -v gname="$shuju_name" -v gsecret="$shuju_secret" '
                            BEGIN { count = 0; in_block = 0; target_block = 0; name_done = 0; secret_done = 0 }
                            $0 ~ "^\\[\\["k"\\]\\]" {
                                count++
                                if (count == n) {
                                    in_block = 1
                                    target_block = 1
                                    print
                                    name_done = 0
                                    secret_done = 0
                                    next
                                }
                                if (count > n) in_block = 0
                            }
                            in_block && target_block {
                                if ($0 ~ "^group_name *= *") { print "group_name = \"" gname "\""; name_done = 1; next }
                                if ($0 ~ "^group_secret *= *") { print "group_secret = \"" gsecret "\""; secret_done = 1; next }
                                if ($0 ~ "^\\[\\[" || $0 ~ "^\\[") {
                                    if (!name_done) print "group_name = \"" gname "\""
                                    if (!secret_done) print "group_secret = \"" gsecret "\""
                                    in_block = 0
                                    target_block = 0
                                }
                            }
                            { print }
                            END {
                                if (target_block) {
                                    if (!name_done) print "group_name = \"" gname "\""
                                    if (!secret_done) print "group_secret = \"" gsecret "\""
                                }
                            }
                            ')
                            ;;
                        acl_chain)
                            local old_name=$(toml_get_aot_val "$a" "$choice" "name")
                            local old_ctype=$(toml_get_aot_val "$a" "$choice" "chain_type")
                            local old_enabled=$(toml_get_aot_val "$a" "$choice" "enabled")
                            local old_daction=$(toml_get_aot_val "$a" "$choice" "default_action")
                            local old_desc=$(toml_get_aot_val "$a" "$choice" "description")
                            shuju_chain_name=""
                            acl_chain_input_ "$old_name" "1" "$old_enabled" "1" "$old_desc"
                            [ -z "$shuju_chain_name" ] && continue
                            conf=$(echo "$conf" | awk -v k="$a" -v n="$choice" -v name="$shuju_chain_name" -v ctype="$shuju_chain_type" -v enabled="$shuju_chain_enabled" -v daction="$shuju_chain_default_action" -v desc="$shuju_chain_description" '
                            BEGIN { count = 0; in_block = 0; target_block = 0; name_done = 0; ctype_done = 0; enabled_done = 0; daction_done = 0; desc_done = 0 }
                            $0 ~ "^\\[\\["k"\\]\\]" {
                                count++
                              if (count == n) {
                                    in_block = 1
                                    target_block = 1
                                    print
                                    name_done = 0; ctype_done = 0; enabled_done = 0; daction_done = 0; desc_done = 0
                                    next
                                }
                                if (count > n) in_block = 0
                            }
                            in_block && target_block {
                                if ($0 ~ "^name *= *") { print "name = \"" name "\""; name_done = 1; next }
                                if ($0 ~ "^chain_type *= *") { if (ctype == "1") print "chain_type = \"blacklist\""; else if (ctype == "2") print "chain_type = \"whitelist\""; ctype_done = 1; next }
                                if ($0 ~ "^enabled *= *") { print "enabled = " enabled; enabled_done = 1; next }
                                if ($0 ~ "^default_action *= *") { if (daction == "1") print "default_action = \"allow\""; else if (daction == "2") print "default_action = \"deny\""; daction_done = 1; next }
                                if ($0 ~ "^description *= *") { if (desc != "") print "description = \"" desc "\""; desc_done = 1; next }
                                if ($0 ~ "^\\[\\[" || $0 ~ "^\\[") {
                                    if (!ne_done) print "nam= \"" name "\""
                                    if (!ctype_done) { if (ctype == "1") print "chain_type = \"blacklist\""; else if (ctype == "2") print "chain_type = \"whitelist\"" }
                                    if (!enabled_done) print "enabled = " enabled
                                    if (!daction_done) { if (daction == "1") print "default_action = \"allow\""; else if (daction == "2") print "default_action = \"deny\"" }
                                    if (!desc_done && desc != "") print "description = \"" desc "\""
                                    in_block = 0
                                    target_block = 0
                                }
                            }
                            { print }
                            END {
                                if (target_block) {
                                    if (!name_done) print "name = \"" name "\""
                                    if (!ctype_done) { if (ctype == "1") print "chain_type = \"blacklist\""; else if (ctype == "2") print "chain_type = \"whitelist\"" }
                                    if (!enabled_done) print "enabled = " enabled
                                    if (!daction_done) { if (daction == "1") print "default_action = \"allow\""; else if (daction == "2") print "default_action = \"deny\"" }
                                    if (!desc_done && desc != "") print "description = \"" desc "\""
                                }
                            }
                            ')
                            ;;
                        acl_rule)
                            local old_name=$(toml_get_aot_val "$a" "$choice" "name")
                            local old_priority=$(toml_get_aot_val "$a" "$choice" "priority")
                            local old_action=$(toml_get_aot_val "$a" "$choice" "action")
                            local old_groups=$(toml_get_aot_val "$a" "$choice" "source_groups")
                            local old_proto=$(toml_get_aot_val "$a" "$choice" "protocol")
                            local old_ports=$(toml_get_aot_val "$a" "$choice" "ports")
                            local old_enabled=$(toml_get_aot_val "$a" "$choice" "enabled")
                            shuju_rule_name=""
                            acl_rule_input_ "$old_name" "$old_priority" "1" "$old_groups" "1" "$old_ports" "$old_enabled"
                            [ -z "$shuju_rule_name" ] && continue
                            conf=$(echo "$conf" | awk -v k="$a" -v n="$choice" -v name="$shuju_rule_name" -v priority="$shuju_rule_priority" -v action="$shuju_rule_action" -v groups="$shuju_rule_source_groups" -v proto="$shuju_rule_protocol" -v ports="$shuju_rule_ports" -v enabled="$shuju_rule_enabled" '
                            function print_groups(str) {
                                if (str == "") { print "source_groups = []"; return }
                                n = split(str, arr, ",")
                                printf "source_groups = ["
                                first = 1
                                for (i = 1; i <= n; i++) {
                                    gsub(/^[[:space:]]+|[[:space:]]+$/, "", arr[i])
                                    if (arr[i] != "") {
                                        if (!first) printf ", "
                                        printf "\"" arr[i] "\""
                                        first = 0
                                    }
                                }
                                print "]"
                            }
                            function print_ports(str) {
                                if (str == "") { print "ports = []"; return }
                                n = split(str, arr, ",")
                                printf "ports = ["
                                first = 1
                                for (i = 1; i <= n; i++) {
                                    gsub(/^[[:space:]]+|[[:space:]]+$/, "", arr[i])
                                    if (arr[i] != "") {
                                        if (!first) printf ", "
                                        printf "\"" arr[i] "\""
                                        first = 0
                                    }
                                }
                                print "]"
                            }
                            BEGIN { count = 0; in_block = 0; target_block = 0; name_done = 0; priority_done = 0; action_done = 0; groups_done = 0; proto_done = 0; ports_done = 0; enabled_done = 0 }
                            $0 ~ "^\\[\\["k"\\]\\]" {
                                count++
                              if (count == n) {
                                    in_block = 1
                                    target_block = 1
                                    print
                                    name_done = 0; priority_done = 0; action_done = 0; groups_done = 0; proto_done = 0; ports_done = 0; enabled_done = 0
                                    next
                                }
                                if (count > n) in_block = 0
                            }
                            in_block && target_block {
                                if ($0 ~ "^name *= *") { print "name = \"" name "\""; name_done = 1; next }
                                if ($0 ~ "^priority *= *") { print "priority = " priority; priority_done = 1; next }
                                if ($0 ~ "^action *= *") { if (action == "1") print "action = \"allow\""; else if (action == "2") print "action = \"deny\""; action_done = 1; next }
                                if ($0 ~ "^source_groups *= *") { print_groups(groups); groups_done = 1; next }
                                if ($0 ~ "^protocol *= *") { if (proto == "1") print "protocol = \"tcp\""; else if (proto == "2") print "protocol = \"udp\""; else if (proto == "3") print "protocol = \"icmp\""; proto_done = 1; next }
                                if ($0 ~ "^ports *= *") { print_ports(ports); ports_done = 1; next }
                                if ($0 ~ "^enabled *= *") { print "enabled = " enabled; enabled_done = 1; next }
                                if ($0 ~ "^\\[\\[" || $0 ~ "^\\[") {
                                    if (!name_do) print "name = \"name "\""
                                    if (!priority_done && priority != "") print "priority = " priority
                                    if (!action_done) { if (action == "1") print "action = \"allow\""; else if (action == "2") print "action = \"deny\"" }
                                    if (!groups_done) print_groups(groups)
                                    if (!proto_done) { if (proto == "1") print "protocol = \"tcp\""; else if (proto == "2") print "protocol = \"udp\""; else if (proto == "3") print "protocol = \"icmp\"" }
                                    if (!ports_done) print_ports(ports)
                                    if (!enabled_done) print "enabled = " enabled
                                    in_block = 0
                                    target_block = 0
                                }
                            }
                            { print }
                            END {
                                if (target_block) {
                                    if (!name_done) print "name = \"" name "\""
                                    if (!priority_done && priority != "") print "priority = " priority
                                    if (!action_done) { if (action == "1") print "action = \"allow\""; else if (action == "2") print "action = \"deny\"" }
                                    if (!groups_done) print_groups(groups)
                                    if (!proto_done) { if (proto == "1") print "protocol = \"tcp\""; else if (proto == "2") print "protocol = \"udp\""; else if (proto == "3") print "protocol = \"icmp\"" }
                                    if (!ports_done) print_ports(ports)
                                    if (!enabled_done) print "enabled = " enabled
                                }
                            }
                            ')
                            ;;
                    esac
                    continue
                fi
                ;;
        esac
    done
}

# 删除数组表项
del_aot_item_() {
    local a=$1
    local fmt=$2
    local choice count not4
    
    not4=''
    while true; do
        clear
        M_AOT_EDIT_ "$a" "$fmt"
        count=$(toml_get_aot_count "$a")
        
        if [ "$count" -eq 0 ]; then
            $echo "${RED_COLOR}没有可删除的项${RES_COLOR}"
            read -n 1
            break
        fi
        
        $echo
        [ "${not4}" = 1 ] && $echo "${RED_COLOR}输入了字符有误，请输入数字！${RES_COLOR}"
        [ "${not4}" = 2 ] && $echo "${RED_COLOR}超出选择范围，请重新输入！${RES_COLOR}"
        read -n 1 -p "选择要删除对应的$($echo "${ORANGE_COLOR}【序号】${RES_COLOR}")（1-$count），按回车返回" choice
        $echo
        
        if [ -n "$choice" ]; then
            if [ "${choice}" != "$(echo ${choice} | grep -oE '[0-9]+')" ]; then
                not4=1
                continue
            fi
            
            if [ "${choice}" -gt "${count}" ]; then
                not4=2
                continue
            fi
            
            conf=$(echo "$conf" | awk -v k="$a" -v n="$choice" '
            BEGIN { count = 0; in_block = 0 }
            $0 ~ "^\\[\\["k"\\]\\]" {
                count++
                if (count == n) {
                    in_block = 1
                    next
                }
                in_block = 0
            }
            in_block {
                if ($0 ~ "^\\[\\[" || $0 ~ "^\\[") {
                    in_block = 0
                    print
                    next
                }
                next
            }
            { print }
            ')
        else
            break
        fi
    done
}

# 启用/禁用数组表项（注释切换）
enabled_aot_item_() {
    local a=$1
    local fmt=$2
    local choice count
    
    while true; do
        clear
        M_AOT_EDIT_ "$a" "$fmt"
        count=$(toml_get_aot_count "$a")
        
        if [ "$count" -eq 0 ]; then
            $echo "${RED_COLOR}没有可操作的项${RES_COLOR}"
            read -n 1
            break
        fi
        
        read -n 1 -p "启用/禁用,$($echo "${ORANGE_COLOR}【序号】${RES_COLOR}")（1-$count），按回车返回" choice
        case $choice in
            "")
                break
                ;;
            *[!0-9]*) 
                $echo "
${RED_COLOR}输入了字符有误，请输入数字！${RES_COLOR}"
                read -n 1 
                ;;
            *)
                if [ "$choice" -ge 1 ] && [ "$choice" -le "$count" ]; then
                    conf=$(echo "$conf" | awk -v k="$a" -v n="$choice" '
                    BEGIN { count = 0; in_block = 0; target_block = 0 }
                    $0 ~ "^\\[\\["k"\\]\\]" {
                        count++
                        if (count == n) {
                            in_block = 1
                            target_block = 1
                            # 切换表头注释状态
                            if ($0 ~ /^#/) {
                                sub(/^#/, "")
                            } else {
                                sub(/^/, "#")
                            }
                            print
                            next
                        }
                        if (count > n) in_block = 0
                    }
                    in_block && target_block {
                        if ($0 ~ "^\\[\\[" || $0 ~ "^\\[") {
                            in_block = 0
                            target_block = 0
                        }
                    }
                    { print }
                    ')
                    continue
                else
                    $echo "
${RED_COLOR}超出选择范围，请重新输入！${RES_COLOR}"
                    read -n 1 
                fi
                ;;
        esac
    done
}

# 数组表项主编辑函数
item_aot_() {
    local a=$1
    local b=$2
    local fmt=$3
    local num2
    
    while true; do
        clear
        M_AOT_EDIT_ "$a" "$fmt"
        
        $echo "

${b}

【 1 】 添加

【 2 】 修改

【 3 】 禁用/启用

【 4 】 删除

【 0 】 返回

请输入对应的【序号】
${RES_COLOR}"|sed "s/【/${O_c}【/g; s/】/】${G_c}/g"
        
        read -n 1 num2
        case $num2 in
            1) 
                add_aot_item_ "$a" "$fmt"
                continue
                ;;
            2) 
                modify_aot_item_ "$a" "$fmt"
                continue
                ;;
            3) 
                enabled_aot_item_ "$a" "$fmt"
                continue
                ;;
            4) 
                del_aot_item_ "$a" "$fmt"
                continue
                ;;
            0|"") 
                break
                ;;
        esac
    done
}


# ============================================================
# 数组编辑函数（原有简单数组）
# ============================================================

# 显示数组项列表（用于编辑）
item_list_() {
    local a=$1
    
    list=$(toml_get_array_raw "$a")
    count=$(echo "$list" | sed -n '$=')
    i=0
    $echo "


-------------------"
    echo "$list" | while IFS= read -r line; do
        i=$(($i+1))
        [ -n "$line" ] && $echo "${ORANGE_COLOR}【 $i 】 ${PINK_COLOR}$line${RES_COLOR}" || $echo "无"
    done
    $echo "-------------------"
}

# 添加数组项
add_item_value_() {
    local a=$1
    local describe=$2
    local permissions=$3
    local b
    
    while true; do
        clear
        
        if [ "$permissions" = "listener" ]; then 
            listener_ "$b"
            b="\"$shuju\""
        elif [ "$permissions" = "route" ]; then 
            read -p "请输入路由 CIDR（如 192.168.6.0/24）：" b
            b="\"$b\""
        elif [ "$permissions" = "exit_node" ]; then 
            read -p "请输入出口节点 IP（如 192.168.60.1）：" b
            b="\"$b\""
        else
            read -p "请输入新的数值：" b
            b="\"$b\""
        fi
        
        [ -n "$(echo $b | tr -d '"' | tr -s '[:space:]')" ] && \
            conf=$(echo "$conf" | awk -v k="$a" -v new="$b" '
            BEGIN { found_key = 0 }
            $0 ~ "^"k" *= *\\[" {
                found_key = 1
                print
                skip = 1
                next
            }
            skip && /^\]/ {
                print "  " new ","
                print
                skip = 0
                next
            }
            skip { print; next }
            { print }
            END {
                if (!found_key) {
                    # 如果 key 不存在，创建新的数组
                    print k " = ["
                    print "  " new ","
                    print "]"
                }
            }')
        
        break
    done
}

# 修改数组项
modify_item_value_() {
    local a=$1
    local describe=$2
    local permissions=$3
    local choice b_old b_new str
    
    while true; do
        clear
        
        item_list_ "$a"
        list=$(toml_get_array_raw "$a")
        count=$(echo "$list" | sed -n '$=')
        
        read -n 1 -p "选择要修改对应的$($echo "${ORANGE_COLOR}【序号】${RES_COLOR}")（1-$count），按回车返回" choice
        $echo
        case $choice in
            "")
                break
                ;;
            0)
                $echo "${RED_COLOR}0序列不存在，请重新输入！${RES_COLOR}"
                read -n 1 
                ;;
            *[!0-9]*) 
                $echo "${RED_COLOR}输入了字符有误，请输入数字！${RES_COLOR}"
                read -n 1 
                ;;
            *)
                if [ -n "$(echo "$conf" | grep "$a")" ] && [ "$choice" -ge 1 ] && [ "$choice" -le "$count" ]; then
                    
                    # 从 raw 列表中提取值（去掉前导空格、引号、尾随逗号和注释标记）
                    str=$(echo "$list" | sed -n "${choice}p" | sed 's/^[[:space:]]*#*[[:space:]]*"//;s/",*[[:space:]]*$//')
                    
                    if [ "$permissions" = "listener" ]; then 
                        listener_ "$str"
                        b_new="$shuju"
                    elif [ "$permissions" = "route" ]; then
                        read_with_default "将${str}修改成（格式: CIDR）：" "$str" b_new
                    elif [ "$permissions" = "exit_node" ]; then
                        read_with_default "将${str}修改成（格式: IP地址）：" "$str" b_new
                    else
                        b_old="$str"
                        read_with_default "将${b_old}修改成,直接回车，则使用默认值：" "$b_old" b_new
                    fi
                    b_new="\"$b_new\""
                    
                    # 替换第 choice 行
                    conf=$(echo "$conf" | awk -v k="$a" -v n="$choice" -v new="$b_new" '
                    $0 ~ "^"k" *= *\\[" {
                        print
                        skip = 1
                        line_no = 0
                        next
                    }
                    skip && /^\]/ {
                        skip = 0
                        print
                        next
                    }
                    skip {
                        line_no++
                        if (line_no == n) {
                            print "  " new ","
                        } else {
                            print
                        }
                        next
                    }
                    { print }
                    ')
                    
                    continue
                fi
                ;;
        esac
    done
}

# 启用/禁用数组项（注释切换）
enabled_item_list_() {
    local a=$1
    local choice
    
    while true; do
        clear
        
        item_list_ "$a"
        list=$(toml_get_array_raw "$a")
        count=$(echo "$list" | sed -n '$=')
        
        $echo
        read -n 1 -p "启用/禁用,$($echo "${ORANGE_COLOR}【序号】${RES_COLOR}")（1-$count），按回车返回" choice
        case $choice in
            "")
                break
                ;;
            0)
                $echo "
${RED_COLOR}0序列不存在，请重新输入！${RES_COLOR}"
                read -n 1 
                ;;
            *[!0-9]*) 
                $echo "
${RED_COLOR}输入了字符有误，请输入数字！${RES_COLOR}"
                read -n 1 
                ;;
            *)
                if [ -n "$(echo "$conf" | grep "$a")" ] && [ "$choice" -ge 1 ] && [ "$choice" -le "$count" ]; then
                    conf=$(echo "$conf" | awk -v k="$a" -v n="$choice" '
                    $0 ~ "^"k" *= *\\[" {
                        print
                        skip = 1
                        line_no = 0
                        next
                    }
                    skip && /^\]/ {
                        skip = 0
                        print
                        next
                    }
                    skip {
                        line_no++
                        if (line_no == n) {
                            if ($0 ~ /^[[:space:]]*#/) {
                                sub(/^([[:space:]]*)#/, "\ ")
                            } else {
                                sub(/^([[:space:]]*)/, "\# ")
                            }
                        }
                        print
                        next
                    }
                    { print }
                    ')
                    continue
                else
                    $echo "
${RED_COLOR}超出选择范围，请重新输入！${RES_COLOR}"
                    read -n 1 
                fi
                ;;
        esac
    done
}

# 删除数组项
del_item_value_() {
    local a=$1
    local choice not4
    
    not4=''
    while true; do
        clear
        
        item_list_ "$a"
        list=$(toml_get_array_raw "$a")
        count=$(echo "$list" | sed -n '$=')
        
        $echo
        [ "${not4}" = 1 ] && $echo "${RED_COLOR}输入了字符有误，请输入数字！${RES_COLOR}"
        [ "${not4}" = 2 ] && $echo "${RED_COLOR}超出选择范围，请重新输入！${RES_COLOR}"
        [ "${not4}" = 3 ] && $echo "${RED_COLOR}0序列不存在，请重新输入！${RES_COLOR}"
        read -n 1 -p "选择要删除对应的$($echo "${ORANGE_COLOR}【序号】${RES_COLOR}")（1-$count），按回车返回" choice
        $echo
        
        if [ -n "$choice" ]; then
            if [ "${choice}" != "$(echo ${choice} | grep -oE '[0-9]+')" ]; then
                not4=1
                continue
            fi
            
            if [ "${choice}" -gt "${count}" ]; then
                not4=2
                continue
            fi
            
            if [ "${choice}" = "0" ]; then
                not4=3
                continue
            fi
            
            conf=$(echo "$conf" | awk -v k="$a" -v n="$choice" '
            $0 ~ "^"k" *= *\\[" {
                print
                skip = 1
                line_no = 0
                next
            }
            skip && /^\]/ {
                skip = 0
                print
                next
            }
            skip {
                line_no++
                if (line_no != n) {
                    print
                }
                next
            }
            { print }
            ')
        else
            break
        fi
    done
}

# ============================================================
# 标量值编辑函数
# ============================================================

# 选择函数
choose_() {
    local a=$1
    local line=$2
    local d=$3
    local i choice not b c j
    
    while true; do
        clear
        line_psc=$(echo "$line" | wc -l)
        i=1
        for j in $line; do
            $echo "$i $j"
            i=$(($i+1))
        done
        
        [ "$not" = 1 ] && $echo "输入有误！重新输入"
        read -n 1 -p "请选择对应的序号并按"回车"确认，开启/关闭该项则只按回车" choice
        
        c=$(echo "${conf}" | grep -- "${a} *= " | head -n 1)
        
        not=0
        
        if [ "$choice" -le "${i}" ]; then
            b=$(echo "$line" | awk 'NR=='"$choice"'{print $0}')
            if [ -z "$c" ]; then 
                conf=$(echo "${conf}" | awk -v k="$a" -v v="$b" '1; END{print k " = \"" v "\""}')
            else 
                conf=$(echo "${conf}" | awk -v k="$a" -v v="$b" -v old="$c" '
                {
                    if ($0 ~ old) {
                        print k " = \"" v "\""
                    } else {
                        print
                    }
                }')
            fi
            break
        else
            if [ -z "$choice" ]; then
                if [ -n "$(echo "${c}" | grep -o '^#')" ]; then
                    conf=$(echo "$conf" | awk -v line="$c" '$0 ~ line {sub(/^#/,"")} 1')
                else
                    if [ -n "$(echo "${conf}" | grep -- "$a *= ")" ]; then 
                        conf=$(echo "$conf" | awk -v line="$c" '$0 ~ line {sub(/^/,"#")} 1')
                    fi
                fi
                break
            else
                not=1
            fi
        fi
    done
}

# 布尔值选择
boolean_() {
    local a=$1
    local d=$2
    local f=$3
    local i re choice b c j line
    
    while true; do
        clear
        line="false
true
$f"
        line_psc=$(echo "$line" | wc -l)
        i=0
        $echo
        $echo
        for j in $line; do
            $echo
            i=$(($i+1))
            $echo "【 $i 】 $j"
        done
        $echo
        $echo "【 0 】启用或关闭该项"
        $echo
        c=$(echo "${conf}" | grep -- "${a} *= ")
        
        read -n 1 -p '请选择对应的序号并按"回车"确认，其中3是默认('$f')开启/关闭该项则只按回车：' choice
        case $choice in
            0)
                if [ -n "$(echo "${c}" | grep -o '^#')" ]; then
                    conf=$(echo "$conf" | awk -v line="$c" '$0 ~ line {sub(/^#/,"")} 1')
                else
                    if [ -n "$(echo "${conf}" | grep -- "$a *= ")" ]; then 
                        conf=$(echo "$conf" | awk -v line="$c" '$0 ~ line {sub(/^/,"#")} 1')
                    fi
                fi
                break
                ;;
            *[!0-9]*)
                echo "错误：请输入数字或↵"
                read -n 1 re
                ;;
            *)
                if [ "$choice" -ge 1 ] && [ "$choice" -le "$i" ]; then
                    b=$(echo "$line" | awk 'NR=='"$choice"'{print $0}')
                    if [ -z "$c" ]; then 
                        conf=$(echo "${conf}" | awk -v k="$a" -v v="$b" '1; END{print k " = " v}')
                    else 
                        conf=$(echo "${conf}" | awk -v k="$a" -v v="$b" -v old="$c" '
                        {
                            if ($0 ~ old) {
                                print k " = " v
                            } else {
                                print
                            }
                        }')
                    fi
                    break
                fi
                ;;
        esac
    done
}

# 标量值修改
modify_key_value() {
    local a=$1
    local d=$2
    local b_new=$3
    
    while true; do
        clear
        $echo
        $echo
        $echo "
    
    
    $d
    
    "
        b=$(toml_get "$a")
        o_b="$b"
        $echo
        
        if [ -z "${b_new}" ]; then
            read_with_default "将${b}修改成,或开启/关闭该项则只按回车：" "${b}" b
        else
            b="${b_new}"
        fi
        
        n_b="$b"
        c=$(echo "${conf}" | grep -- "${a} *= " | grep -v "_${a}")
        
        if [ -n "$b" ]; then
            if [ "${o_b}" = "${n_b}" ]; then
                break
            fi
            
            if [ -z "$c" ]; then
                conf=$(echo "${conf}" | awk -v k="$a" -v v="$b" '1; END{print k " = \"" v "\""}')
            else
                conf=$(echo "${conf}" | awk -v k="$a" -v v="$b" -v old="$c" '
                {
                    if ($0 ~ old) {
                        print k " = \"" v "\""
                    } else {
                        print
                    }
                }')
            fi
            break
        else
            if [ -n "$(echo "${c}" | grep -o '^#')" ]; then 
                conf=$(echo "$conf" | awk -v line="$c" '$0 ~ line {sub(/^#/,"")} 1')
            else
                if [ -n "$(echo "${conf}" | grep -- "${a} *= ")" ]; then 
                    conf=$(echo "$conf" | awk -v line="$c" '$0 ~ line {sub(/^/,"#")} 1')
                fi
            fi
            break
        fi
    done
}

# 整数修改
modify_key_value_int() {
    local a=$1
    local d=$2
    local b_new=$3
    
    while true; do
        clear
        $echo
        $echo
        $echo "
    
    
    $d
    
    "
        b=$(toml_get "$a")
        o_b="$b"
        $echo
        
        if [ -z "${b_new}" ]; then
            read_with_default "将${b}修改成,或开启/关闭该项则只按回车：" "${b}" b
        else
            b="${b_new}"
        fi
        
        n_b="$b"
        c=$(echo "${conf}" | grep -- "${a} *= " | grep -v "_${a}")
        
        if [ -n "$b" ]; then
            if [ "${o_b}" = "${n_b}" ]; then
                break
            fi
            
            if [ -z "$c" ]; then
                conf=$(echo "${conf}" | awk -v k="$a" -v v="$b" '1; END{print k " = " v}')
            else
                conf=$(echo "${conf}" | awk -v k="$a" -v v="$b" -v old="$c" '
                {
                    if ($0 ~ old) {
                        print k " = " v
                    } else {
                        print
                    }
                }')
            fi
            break
        else
            if [ -n "$(echo "${c}" | grep -o '^#')" ]; then 
                conf=$(echo "$conf" | awk -v line="$c" '$0 ~ line {sub(/^#/,"")} 1')
            else
                if [ -n "$(echo "${conf}" | grep -- "${a} *= ")" ]; then 
                    conf=$(echo "$conf" | awk -v line="$c" '$0 ~ line {sub(/^/,"#")} 1')
                fi
            fi
            break
        fi
    done
}

# 布尔值修改（简化的 true/false 切换）
modify_key_value_bool() {
    local a=$1
    local d=$2
    
    c=$(echo "${conf}" | grep -- "${a} *= ")
    current_val=$(toml_get "$a")
    
    if [ "$current_val" = "true" ]; then
        new_val="false"
    else
        new_val="true"
    fi
    
    if [ -z "$c" ]; then
        conf=$(echo "${conf}" | awk -v k="$a" '1; END{print k " = true"}')
    else
        conf=$(echo "${conf}" | awk -v k="$a" -v v="$new_val" -v old="$c" '
        {
            if ($0 ~ old) {
                print k " = " v
            } else {
                print
            }
        }')
    fi
}

# ============================================================
# 多参数编辑主函数（原有简单数组）
# ============================================================

item_() {
    local a=$1
    local b=$2
    local c=$3
    local d=$4
    local num2
    
    while true; do
        clear
        item_list_ "$a"
        
        $echo "

${b}

【 1 】 添加

【 2 】 修改

【 3 】 禁用/启用

【 4 】 删除

【 0 】 返回

请输入对应的【序号】
${RES_COLOR}"|sed "s/【/${O_c}【/g; s/】/】${G_c}/g"
        
        read -n 1 num2
        case $num2 in
            1) 
                add_item_value_ "$a" "$c" "$d"
                continue
                ;;
            2) 
                modify_item_value_ "$a" "$c" "$d"
                continue
                ;;
            3) 
                enabled_item_list_ "$a"
                continue
                ;;
            4) 
                del_item_value_ "$a"
                continue
                ;;
            0|"") 
                break
                ;;
        esac
    done
}

# 清理空数组：如果数组没有项，删除 key 行
clean_empty_array() {
    local a=$1
    local has_items
    has_items=$(toml_get_array "$a")
    if [ -z "$has_items" ] && [ -n "$(echo "$conf" | grep -- "^$a *= *\[")" ]; then
        conf=$(echo "$conf" | awk -v k="$a" '
        $0 ~ "^"k" *= *\\[" { skip = 1; next }
        skip && /^\]/ { skip = 0; next }
        skip { next }
        { print }
        ')
    fi
}


# ============================================================
# 主菜单循环
# ============================================================
# ============================================================
# 辅助函数：保存配置 & 查看配置
# ============================================================

# 保存配置（按规范顺序排列各节）
save_config_() {
    CHANGED=1
    save_conf=$(echo "$conf" | awk '
    # 连续空行合并为一个
    /^$/ { if (!blank) { print; blank = 1 } next }
    { blank = 0; print }
    ' | awk '
    BEGIN { current = "top" }
    /^\[network_identity\]/ { current = "network_identity" }
    /^\[\[peer\]\]/         { current = "peer" }
    /^\[\[proxy_network\]\]/ { current = "proxy_network" }
    /^\[acl\.acl_v1\.group\]/ { current = "acl" }
    /^\[\[acl\.acl_v1\.group\.declares\]\]/ { current = "acl" }
    /^\[\[acl\.acl_v1\.chains\]\]/ { current = "acl" }
    /^\[\[acl\.acl_v1\.chains\.rules\]\]/ { current = "acl" }
    /^\[vpn_portal_config\]/ { current = "vpn_portal_config" }
    /^\[\[port_forward\]\]/  { current = "port_forward" }
    /^\[flags\]/             { current = "flags" }
    {
        if (buf[current] == "")
            buf[current] = $0
        else
            buf[current] = buf[current] "\n" $0
    }
    END {
        n = split("top,network_identity,peer,proxy_network,acl,vpn_portal_config,port_forward,flags", order, ",")
        for (i = 1; i <= n; i++) {
            s = order[i]
            if (buf[s] != "")
                print buf[s]
        }
    }
    '| sed -E "{
        s/\[\[/\n\[\[/g
        s/\[network_identity\]/\n\[network_identity\]/g
        s/\[flags\]/\n\[flags\]/g
    }")
    if [ -z "$FILE" ];then
        echo "$save_conf" > "${SCRIPT_DIR}/easytier.toml"
        $echo "${GREEN_LIGHT_COLOR}配置已保存到 ${SCRIPT_DIR}/easytier.toml${RES_COLOR}"
    else
        echo "$save_conf" > "$FILE"
        $echo "${GREEN_LIGHT_COLOR}配置已保存到 $FILE${RES_COLOR}"
    fi
}

# 查看当前配置
view_config_() {
    clear
    view_conf=$(echo "$conf" | awk '
    # 连续空行合并为一个
    /^$/ { if (!blank) { print; blank = 1 } next }
    { blank = 0; print }
    ' | awk '
    BEGIN { current = "top" }
    /^\[network_identity\]/ { current = "network_identity" }
    /^\[\[peer\]\]/         { current = "peer" }
    /^\[\[proxy_network\]\]/ { current = "proxy_network" }
    /^\[acl\.acl_v1\.group\]/ { current = "acl" }
    /^\[\[acl\.acl_v1\.group\.declares\]\]/ { current = "acl" }
    /^\[\[acl\.acl_v1\.chains\]\]/ { current = "acl" }
    /^\[\[acl\.acl_v1\.chains\.rules\]\]/ { current = "acl" }
    /^\[vpn_portal_config\]/ { current = "vpn_portal_config" }
    /^\[\[port_forward\]\]/  { current = "port_forward" }
    /^\[flags\]/             { current = "flags" }
    {
        if (buf[current] == "")
            buf[current] = $0
        else
            buf[current] = buf[current] "\n" $0
    }
    END {
        n = split("top,network_identity,peer,proxy_network,acl,vpn_portal_config,port_forward,flags", order, ",")
        for (i = 1; i <= n; i++) {
            s = order[i]
            if (buf[s] != "")
                print buf[s]
        }
    }
    ')
    $echo "
-------------------------------
$view_conf${RES_COLOR}
-------------------------------" | sed -E "{
        s/([a-z_0-9-]+) *=/${O_c}\1 ${M_c}=${G_c}/
        s/\[\[/\n\[\[/g
        s/\[network_identity\]/\n${R_c}\[network_identity\]/g
        s/\[flags\]/\n${R_c}[flags\]/g
        s/\[\[/${R_c}&/g
        s/\]\]/&${R_c}/g
        s/\#/${C_c}#/g
    }"
    read -n 1
}

acl_config() {
while true;do
clear
    $echo "
======EasyTier 参数选项（TOML 配置文件）======
${RES_COLOR}【 1 】 --------->常用配置<--------${RES_COLOR}
${RES_COLOR}【 2 】 --------->高级配置<--------${RES_COLOR}
${RES_COLOR}【 3 】 <---------访问控制-------->${RES_COLOR}
【 01 】组成员列表：
$(M_1 'acl.acl_v1.group.members')
【 02 】*组声明：
$(M_AOT_ 'acl.acl_v1.group.declares' 'acl_declare')
【 03 】*规则链：
$(M_AOT_ 'acl.acl_v1.chains' 'acl_chain')
【 04 】*规则：
$(M_AOT_ 'acl.acl_v1.chains.rules' 'acl_rule')

————————————————————————————————
${ORANGE_COLOR}【 c 】 查看当前配置${RES_COLOR}
${ORANGE_COLOR}【 s 】 保存配置${RES_COLOR}
${ORANGE_COLOR}【 n 】 不保存配置${RES_COLOR}

请输入对应的【序号】"|sed "s/【/${O_c}【/g; s/】/】${R_c}/g; s/：/：${R_c}/g"
    read -n 2 num
    case $num in
        01) 
            item_ 'acl.acl_v1.group.members' 'ACL组成员列表\n每行一个组名称' '组名称' 'acl_group'
            clean_empty_array 'acl.acl_v1.group.members'
            ;;
        02)
            item_aot_ 'acl.acl_v1.group.declares' 'ACL组声明列表\n每项为一个 [[acl.acl_v1.group.declares]] 表\n包含 group_name、group_secret 字段' 'acl_declare'
            ;;
        03)
            item_aot_ 'acl.acl_v1.chains' 'ACL规则链列表\n每项为一个 [[acl.acl_v1.chains]] 表\n包含 name、chain_type、enabled、default_action、description 字段' 'acl_chain'
            ;;
        04)
            item_aot_ 'acl.acl_v1.chains.rules' 'ACL规则列表\n每项为一个 [[acl.acl_v1.chains.rules]] 表\n包含 name、priority、action、source_groups、protocol、ports、enabled 字段' 'acl_rule'
            ;;
        n|N) 
            CHANGED=""
            return
            ;;
        s|S)
            save_config_
            break
            ;;
        c|C) 
            view_config_
            ;;
        1) 
            break
            ;;
        2) 
            Advanced_config
            break
            ;;
    esac
done
[ -n "$CHANGED" ] && return
}

Advanced_config() {
while true;do
clear
    $echo "
======EasyTier 参数选项（TOML 配置文件）======
${RES_COLOR}【 1 】 --------->常用配置<--------${RES_COLOR}
${RES_COLOR}【 2 】 <---------高级配置-------->${RES_COLOR}
【 01 】$(SC_ 'ipv6_public_addr_auto')自动获取公网IPv6：$(S_ 'ipv6_public_addr_auto')
【 02 】$(SC_ 'socks5_proxy')Socks5代理：$(S_ 'socks5_proxy')
【 03 】监听映射列表：
$(M_1 'mapped_listeners')
【 04 】出口节点列表：
$(M_1 'exit_nodes')
【 05 】自定义路由列表：
$(M_1 'routes')
【 06 】$(SC_ 'client_cidr')VPN客户端CIDR：$(S_ 'client_cidr')
【 07 】$(SC_ 'wireguard_listen')WireGuard监听：$(S_ 'wireguard_listen')
【 08 】*端口转发：
$(M_AOT_ 'port_forward' 'port_forward')
【 09 】$(SC_ 'accept_dns')启用魔法DNS：$(S_ 'accept_dns')
【 10 】$(SC_ 'dev_name')TUN接口名称：$(S_ 'dev_name')
【 11 】$(SC_ 'disable_kcp_input')禁用KCP输入：$(S_ 'disable_kcp_input')
【 12 】$(SC_ 'disable_p2p')禁用P2P：$(S_ 'disable_p2p')
【 13 】$(SC_ 'disable_quic_input')禁用QUIC输入：$(S_ 'disable_quic_input')
【 14 】$(SC_ 'disable_sym_hole_punching')禁用对称NAT打洞：$(S_ 'disable_sym_hole_punching')
【 15 】$(SC_ 'disable_tcp_hole_punching')禁用TCP打洞：$(S_ 'disable_tcp_hole_punching')
【 16 】$(SC_ 'disable_udp_hole_punching')禁用UDP打洞：$(S_ 'disable_udp_hole_punching')
【 17 】$(SC_ 'disable_upnp')禁用UPnP：$(S_ 'disable_upnp')
【 18 】$(SC_ 'enable_exit_node')启用出口节点：$(S_ 'enable_exit_node')
【 19 】$(SC_ 'enable_ipv6')启用IPv6：$(S_ 'enable_ipv6')
【 20 】$(SC_ 'enable_kcp_proxy')启用KCP代理：$(S_ 'enable_kcp_proxy')
【 21 】$(SC_ 'enable_quic_proxy')启用QUIC代理：$(S_ 'enable_quic_proxy')
【 22 】$(SC_ 'enable_udp_broadcast_relay')UDP广播中继：$(S_ 'enable_udp_broadcast_relay')
【 23 】$(SC_ 'instance_recv_bps_limit')实例接收限速：$(S_ 'instance_recv_bps_limit')
【 24 】$(SC_ 'latency_first')延迟优先模式：$(S_ 'latency_first')
【 25 】$(SC_ 'lazy_p2p')延迟P2P：$(S_ 'lazy_p2p')
【 26 】$(SC_ 'need_p2p')需要P2P：$(S_ 'need_p2p')
【 27 】$(SC_ 'no_tun')无TUN模式：$(S_ 'no_tun')
【 28 】$(SC_ 'p2p_only')仅P2P：$(S_ 'p2p_only')
【 29 】$(SC_ 'private_mode')私有模式：$(S_ 'private_mode')
【 30 】$(SC_ 'proxy_forward_by_system')系统转发：$(S_ 'proxy_forward_by_system')
【 31 】$(SC_ 'relay_all_peer_rpc')转发RPC包：$(S_ 'relay_all_peer_rpc')
【 32 】$(SC_ 'relay_network_whitelist')网络白名单：$(S_ 'relay_network_whitelist')
【 33 】$(SC_ 'use_smoltcp')用户态协议栈：$(S_ 'use_smoltcp')
【 34 】$(SC_ 'bind_device')仅使用物理网卡：$(S_ 'bind_device')

${RES_COLOR}【 3 】 --------->访问控制<--------${RES_COLOR}
————————————————————————————————
${ORANGE_COLOR}【 c 】 查看当前配置${RES_COLOR}
${ORANGE_COLOR}【 s 】 保存配置${RES_COLOR}
${ORANGE_COLOR}【 n 】 不保存配置${RES_COLOR}

请输入对应的【序号】"|sed "s/【/${O_c}【/g; s/】/】${R_c}/g; s/：/：${R_c}/g"

    read -n 2 num
    case $num in
        01) 
            modify_key_value_bool 'ipv6_public_addr_auto' '是否自动获取公网IPv6'
            ;;
        02) 
            modify_key_value 'socks5_proxy' 'Socks5代理地址（如 socks5://0.0.0.0:1080）'
            ;;
        03)
            item_ 'mapped_listeners' '监听映射列表\n格式：协议://IP:端口' '监听映射地址' 'listener'
            clean_empty_array 'mapped_listeners'
            ;;
        04)
            item_ 'exit_nodes' '出口节点列表\n每行一个IP地址' '出口节点IP' 'exit_node'
            clean_empty_array 'exit_nodes'
            ;;
        05)
            item_ 'routes' '自定义路由列表\n每行一个CIDR网段' '路由CIDR' 'route'
            clean_empty_array 'routes'
            ;;
        06) 
            modify_key_value 'client_cidr' 'VPN Portal 客户端CIDR（如 10.144.144.0/24）'
            ;;
        07) 
            modify_key_value 'wireguard_listen' 'WireGuard监听地址（如 0.0.0.0:22022）'
            ;;
        08)
            item_aot_ 'port_forward' '端口转发列表\n每项为一个 [[port_forward]] 表\n包含 bind_addr、dst_addr、proto 字段' 'port_forward'
            ;;
        09) 
            modify_key_value_bool 'accept_dns' '启用魔法DNS'
            ;;
        10) 
            modify_key_value 'dev_name' 'TUN接口名称（如 tun0）'
            ;;
        11) 
            modify_key_value_bool 'disable_kcp_input' '禁用KCP输入'
            ;;
        12) 
            modify_key_value_bool 'disable_p2p' '禁用P2P连接'
            ;;
        13) 
            modify_key_value_bool 'disable_quic_input' '禁用QUIC输入'
            ;;
        14) 
            modify_key_value_bool 'disable_sym_hole_punching' '禁用对称NAT打洞'
            ;;
        15) 
            modify_key_value_bool 'disable_tcp_hole_punching' '禁用TCP打洞'
            ;;
        16)     
            modify_key_value_bool 'disable_udp_hole_punching' '禁用UDP打洞'
            ;;
        17) 
            modify_key_value_bool 'disable_upnp' '禁用UPnP'
            ;;
        18) 
            modify_key_value_bool 'enable_exit_node' '启用出口节点'
            ;;
        19) 
            modify_key_value_bool 'enable_ipv6' '启用IPv6'
            ;;
        20) 
            modify_key_value_bool 'enable_kcp_proxy' '启用KCP代理'
            ;;
        21) 
            modify_key_value_bool 'enable_quic_proxy' '启用QUIC代理'
            ;;
        22) 
            modify_key_value_bool 'enable_udp_broadcast_relay' '启用UDP广播中继'
            ;;
        23) 
            modify_key_value 'instance_recv_bps_limit' '实例接收速率限制（bps）'
            ;;
        24) 
            modify_key_value_bool 'latency_first' '开启延迟优先模式'
            ;;
        25) 
            modify_key_value_bool 'lazy_p2p' '延迟P2P连接'
            ;;
        26) 
            modify_key_value_bool 'need_p2p' '需要P2P连接'
            ;;
        27) 
            modify_key_value_bool 'no_tun' '无TUN模式'
            ;;
        28) 
            modify_key_value_bool 'p2p_only' '仅P2P模式'
            ;;
        40) 
            modify_key_value_bool 'private_mode' '启用私有模式'
            ;;
        30) 
            modify_key_value_bool 'proxy_forward_by_system' '使用系统转发代理'
            ;;
        31)     
            modify_key_value_bool 'relay_all_peer_rpc' '转发所有RPC包'
            ;;
        32) 
            modify_key_value 'relay_network_whitelist' '网络白名单（空格分隔的网络名称）'
            ;;
        33) 
            modify_key_value_bool 'use_smoltcp' '使用用户态协议栈'
            ;;
        34) 
            modify_key_value_bool 'bind_device' '仅使用物理网卡'
            ;;
        n|N) 
            CHANGED=""
            return
            ;;
        s|S)
            save_config_
            break
            ;;
        c|C) 
            view_config_
            ;;
        1) 
            break
            ;;
        3) 
            acl_config
            break
            ;;
    esac
done
[ -n "$CHANGED" ] && return
}

while true; do
    clear
    
    $echo "

======EasyTier 参数选项（TOML 配置文件）======
${RES_COLOR}【 1 】 <---------常用配置-------->${RES_COLOR}
【 00 】 粘贴配置文件
【 01 】$(SC_ 'instance_name')实例名称：$(S_ 'instance_name')
【 02 】$(SC_ 'hostname')主机名：$(S_ 'hostname')
【 03 】$(SC_ 'instance_id')实例ID：$(S_ 'instance_id')
【 04 】$(SC_ 'ipv4')*虚拟IPv4地址：$(S_ 'ipv4')
【 05 】$(SC_ 'dhcp')自动获取IP：$(S_ 'dhcp')
【 06 】$(SC_ 'network_name')*网络名称：$(S_ 'network_name')
【 07 】$(SC_ 'network_secret')*网络密钥：$(S_ 'network_secret')
【 08 】*对等节点连接：
$(M_AOT_ 'peer' 'peer')
【 09 】*监听协议列表：
$(M_1 'listeners')
【 10 】*代理子网：
$(M_AOT_ 'proxy_network' 'proxy_network')
【 11 】$(SC_ 'enable_encryption')禁用加密（默认是加密 true）：$(S_ 'enable_encryption')
【 12 】$(SC_ 'encryption_algorithm')加密算法（默认 aes-gcm）：$(S_ 'encryption_algorithm')
【 13 】$(SC_ 'multi_thread')多线程（默认开启 true）：$(S_ 'multi_thread')

${RES_COLOR}【 2 】 --------->高级配置<--------${RES_COLOR}
${RES_COLOR}【 3 】 --------->访问控制<--------${RES_COLOR}
——————————————————————————————————————
${ORANGE_COLOR}【 c 】 查看当前配置${RES_COLOR}
${ORANGE_COLOR}【 s 】 保存配置${RES_COLOR}
${ORANGE_COLOR}【 n 】 不保存配置${RES_COLOR}

请输入对应的【序号】"|sed "s/【/${O_c}【/g; s/】/】${R_c}/g; s/：/：${R_c}/g"
    
    read -n 2 num
    case $num in
        00) # 粘贴配置文件
            clear
            $echo "${ORANGE_COLOR}=== 粘贴 TOML 配置文件 ===${RES_COLOR}"
            $echo ""
            $echo "${DARK_COLOR}请将 TOML 配置文件内容粘贴到终端，然后按 Ctrl+D 结束：${RES_COLOR}"
            $echo "${DARK_COLOR}（Linux/Mac/Git Bash: Ctrl+D  |  Windows CMD: Ctrl+Z 后回车）${RES_COLOR}"
            $echo ""
             pasted=$(cat 2>/dev/null)
            if [ -z "$pasted" ]; then
                $echo ""
                $echo "${RED_COLOR}未检测到粘贴内容，操作取消。${RES_COLOR}"
                read -n 1
                break
            fi
            # 用粘贴的内容替换 raw_conf 并重新规范化（与脚本初始化逻辑一致）
            raw_conf="$pasted"
            conf=$(echo "$raw_conf" | awk '''
            # 匹配单行数组: key = ["item1", "item2", ...]
            /^[a-z0-9_]+ = \[.*\]/ {
                key = $1
                line = $0
                sub("^"key" = [[]", "", line)
                sub(/].*$/, "", line)
                print key " = ["
                n = split(line, items, "\"")
                for (i = 1; i <= n; i++) {
                    gsub(/^[[:space:]]+|[[:space:]]+$/, "", items[i])
                    if (i % 2 == 0 && items[i] != "") {
                        print "  \"" items[i] "\","
                    }
                }
                print "]"
                next
            }
            # 其他行原样输出
            { print }
            ''')
            CHANGED=1
            $echo ""
            $echo "${GREEN_LIGHT_COLOR}✓ 配置文件已粘贴并解析成功！${RES_COLOR}"
            $echo "${DARK_COLOR}（按 c 查看当前配置，按 s 保存）${RES_COLOR}"
            read -n 1
            ;;
        
        # === 基本配置 ===
        01) 
            modify_key_value 'instance_name' '实例名称'
            ;;
        
        02) 
            modify_key_value 'hostname' '主机名'
            ;;
        
        03) 
            modify_key_value 'instance_id' '实例ID（UUID格式）'
            ;;
        
        04) 
            modify_key_value 'ipv4' '虚拟IPv4地址（CIDR格式，如 10.1.0.10/24）'
            ;;
        
        05) 
            modify_key_value_bool 'dhcp' '是否自动获取IP'
            ;;
        
        # === 网络身份 ===
        06) 
            modify_key_value 'network_name' '网络名称（必填）'
            ;;
        
        07) 
            modify_key_value 'network_secret' '网络密钥（必填）'
            ;;
        
        # === 对等节点 ===
        08)
            item_aot_ 'peer' '对等节点连接列表\n每项为一个 [[peer]] 表，包含 uri 字段\n格式：tcp://域名:端口' 'peer'
            ;;
        
        09) 
            item_ 'listeners' '监听协议列表\n格式：协议://IP:端口\n支持 tcp/udp/wg/ws/wss/quic/faketcp/http/https/txt/srv' '监听地址' 'listener'
            clean_empty_array 'listeners'
            ;;
        
        # === 代理子网 ===
        10)
            item_aot_ 'proxy_network' '代理子网列表\n每项为一个 [[proxy_network]] 表\n包含 cidr 和可选的 mapped_cidr' 'proxy_network'
            ;;
        
        11) 
            modify_key_value_bool 'enable_encryption' '启用加密'
            ;;
        
        12) 
            list="xor
chacha20
aes-gcm
aes-gcm-256
openssl-aes128-gcm
openssl-aes256-gcm
openssl-chacha20"
            choose_ 'encryption_algorithm' "$list" "加密算法"
            ;;
        
        13) 
            modify_key_value_bool 'multi_thread' '多线程（默认开启）'
            ;;
    
        
        n|N) 
            CHANGED=""
            return
            ;;
        
        s|S)
            save_config_
            break
            
            ;;
        c|C) 
            view_config_
            ;;
        2) 
            Advanced_config
            [ -n "$CHANGED" ] && break
            ;;
        3) 
            acl_config
            [ -n "$CHANGED" ] && break
            ;;
        
    esac
    
    # 自动补全默认值
    # [ -z "$(echo "$conf" | grep -- '^network_name *= ')" ] && modify_key_value 'network_name' '网络名称（必填）'
    # [ -z "$(echo "$conf" | grep -- '^network_secret *= ')" ] && modify_key_value 'network_secret' '网络密钥（必填）'
    # [ -z "$(echo "$conf" | grep -- '^instance_name *= ')" ] && modify_key_value 'instance_name' '实例名称' 'node-01'
    # [ -z "$(echo "$conf" | grep -- '^hostname *= ')" ] && modify_key_value 'hostname' '主机名' "$(uname -n)"
    # [ -z "$(echo "$conf" | grep -- '^ipv4 *= ')" ] && modify_key_value 'ipv4' '虚拟IPv4地址' '10.144.144.10/24'
    
    # 添加生成日期注释
    conf=$(echo "$conf" | sed '/# 配置文件生成日期/d' | sed '/^$/d')
    conf=$(echo "$conf" | sed "$ a # 配置文件生成日期:$(TZ=UTC-8 date -R +%Y年%m月%d日\ %X)")
    
done