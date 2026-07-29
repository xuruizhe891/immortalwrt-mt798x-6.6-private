#!/usr/bin/lua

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

    -- rz: v8.1 | wait_for_* 轮询函数族 | TL-7DR7230 v2
    -- reason: MT7992 闭源驱动模块加载和网络接口出现存在时序不确定性。
    --         原代码用固定 sleep(1)/sleep(3) 等待，在慢速启动（如 NAND 校验
    --         失败后走识别路径）时可能不够，导致 ifup 操作失败。
    -- date: 2026-06-21
    -- protect: merge=ours
    --         改为轮询等待，超时可配，更可靠。
    -- history: v9.1 新增，上游无此系列函数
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
        local is_up = flags % 2 == 1
        return up and is_up or not is_up
    end, timeout, interval)
end

function mtwifi_utils.sleep(s)
    local sec = math.floor(s)
    local nsec = math.floor((s - sec) * 1e9)
    nixio.nanosleep(sec, nsec)
end

function mtwifi_utils.log2file(str)
    logfile = io.open(mtwifi_logfile, "a")
    logfile:write(os.date("%H:%M:%S", os.time()) .. " " .. str .. "\n")
    logfile:close()
end

return mtwifi_utils
