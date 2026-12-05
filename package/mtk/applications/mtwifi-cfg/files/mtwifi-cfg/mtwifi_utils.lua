#!/usr/bin/lua

--[[
 * ECR 变更索引:
 * - ECR-v11-071: 固定延时改为按状态轮询; 二次提交补充各等待条件的用途与判据说明
 * - ECR-v11-097: 日志写入前对敏感字段脱敏; 日志文件权限收紧为 0600
]]

local mtwifi_utils = {}

local nixio = require "nixio"
local mtwifi_logfile = "/tmp/mtwifi.log"

function mtwifi_utils.esc(x)
    return (x:gsub('%%', '%%%%')
             :gsub('^%^', '%%^')
             :gsub('%$$', '%%$')
             :gsub('%(', '%%(')
             :gsub('%)', '%%)')
             :gsub('%.', '%%.')
             :gsub('%[', '%%[')
             :gsub('%]', '%%]')
             :gsub('%*', '%%*')
             :gsub('%+', '%%+')
             :gsub('%-', '%%-')
             :gsub('%?', '%%?'))
end

function mtwifi_utils.trim(s)
    if s then return (s:gsub("^%s*(.-)%s*$", "%1")) end
end

function mtwifi_utils.exists(path)
    local fp = io.open(path, "rb")
    if fp then fp:close() end
    return fp ~= nil
end

function mtwifi_utils.read_pipe(pipe)
    local retry_count = 10
    local fp, txt, err
    repeat
        fp = io.popen(pipe)
        txt, err = fp:read("*a")
        fp:close()
        retry_count = retry_count - 1
    until err == nil or retry_count == 0
    return txt
end

function mtwifi_utils.__cfg2list(str)
    -- delimeter == ";"
    local i = 1
    local list = {}
    for k in string.gmatch(str, "([^;]+)") do
        list[i] = k
        i = i + 1
    end
    return list
end

function mtwifi_utils.token_set(str, n, v)
    -- n start from 1
    -- delimeter == ";"
    if not str then return end
    if v == nil then return end
    local tmp = mtwifi_utils.__cfg2list(str)
    if type(v) ~= type("") and type(v) ~= type(0) then
        nixio.syslog("err", "invalid value type in token_set, "..type(v))
        return
    end
    if #tmp < tonumber(n) then
        for i=#tmp, tonumber(n) do
            if not tmp[i] then
                tmp[i] = v -- pad holes with v !
            end
        end
    else
        tmp[n] = v
    end
    return table.concat(tmp, ";"):gsub("^;*(.-);*$", "%1"):gsub(";+",";")
end

function mtwifi_utils.token_get(str, n, v)
    -- n starts from 1
    -- v is the backup in case token n is nil
    if not str then return v end
    local tmp = mtwifi_utils.__cfg2list(str)
    return tmp[tonumber(n)] or v
end

-- ECR-v11-071: 重复调用 check_fn 直到其为真或累计等待达到 timeout, 供模块是否加载、
-- 模块是否卸载、接口是否出现、接口 up 位是否与期望一致这些等待条件共用。
function mtwifi_utils.wait_for_condition(check_fn, timeout, interval)
    timeout = timeout or 10
    interval = interval or 0.2
    local elapsed = 0
    while true do
        if check_fn() then
            return true
        end
        if elapsed >= timeout then
            return false
        end
        mtwifi_utils.sleep(interval)
        elapsed = elapsed + interval
    end
end

function mtwifi_utils.wait_for_module_loaded(module, timeout, interval)
    return mtwifi_utils.wait_for_condition(function()
        return mtwifi_utils.exists("/sys/module/" .. module)
    end, timeout, interval)
end

function mtwifi_utils.wait_for_module_unloaded(module, timeout, interval)
    return mtwifi_utils.wait_for_condition(function()
        return not mtwifi_utils.exists("/sys/module/" .. module)
    end, timeout, interval)
end

function mtwifi_utils.wait_for_iface(ifname, timeout, interval)
    return mtwifi_utils.wait_for_condition(function()
        return mtwifi_utils.exists("/sys/class/net/" .. ifname)
    end, timeout, interval)
end

function mtwifi_utils.wait_for_iface_state(ifname, up, timeout, interval)
    if not ifname or #ifname == 0 then
        return false
    end
    local flags_path = "/sys/class/net/" .. ifname .. "/flags"
    return mtwifi_utils.wait_for_condition(function()
        local fp = io.open(flags_path, "r")
        local flags = 0
        if fp then
            flags = tonumber(fp:read("*l")) or 0
            fp:close()
        end
        -- ECR-v11-071: /sys/class/net/<接口>/flags 的 bit0 是 IFF_UP, 故按位与 1 判 up,
        -- 不读 operstate, 也不以接口存在与否代替。
        local is_up = flags % 2 == 1
        -- ECR-v11-071: up 为真时等接口变为 up, 为假时等接口变为 down。
        if up then return is_up else return not is_up end
    end, timeout, interval)
end

function mtwifi_utils.sleep(s)
    -- ECR-v11-071: os.clock 返回进程占用的处理器时间, 不是实际经过的时间, 以它做等待上界
    -- 会在进程被调度出去时提前结束、在被抢占时无限延长。nanosleep 按实际时间挂起本进程。
    local sec = math.floor(s)
    local nsec = math.floor((s - sec) * 1e9)
    nixio.nanosleep(sec, nsec)
end

-- ECR-v11-097: 写日志前按字段名替换口令类值, 避免完整配置进入 /tmp/mtwifi.log。
local redact_keys = {
    key = true,
    password = true,
    passphrase = true,
    secret = true,
    psk = true,
}

local function is_sensitive_key(k)
    local name = string.lower(k)
    if redact_keys[name] then
        return true
    end
    return name:match("^wpapsk") ~= nil
        or name:match("wpapsk$") ~= nil
        or name:match("radius_key") ~= nil
end

function mtwifi_utils.redact(value)
    if type(value) ~= "table" then
        return value
    end
    local out = {}
    for k, v in pairs(value) do
        if type(k) == "string" and is_sensitive_key(k) then
            out[k] = "***"
        else
            out[k] = mtwifi_utils.redact(v)
        end
    end
    return out
end

function mtwifi_utils.log2file(str)
    local logfile = nixio.open(mtwifi_logfile, "a", 384) -- 0600
    if not logfile then
        return
    end
    logfile:write(os.date("%H:%M:%S", os.time()) .. " " .. str .. "\n")
    logfile:close()
    nixio.fs.chmod(mtwifi_logfile, 384) -- 0600, 覆盖已存在文件的旧权限
end

return mtwifi_utils
