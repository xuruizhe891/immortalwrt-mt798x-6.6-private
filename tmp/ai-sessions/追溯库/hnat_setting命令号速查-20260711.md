# hnat_setting 命令号速查（2026-07-11）

> 来源：`target/linux/mediatek/files-6.6/drivers/net/ethernet/mediatek/mtk_hnat/hnat_debugfs.c:953-961`
> 写入路径：`echo "<命令号> <参数>" > /sys/kernel/debug/hnat/hnat_setting`

| 命令号 | 函数 | 参数 | 用途 |
|--------|------|------|------|
| 0 | `cr_set_usage` | — | 帮助 |
| 1 | `binding_threshold` | 数值 | PPE绑定阈值 |
| 2 | `tcp_bind_lifetime` | 秒 | TCP绑定生命周期 |
| 3 | `fin_bind_lifetime` | 秒 | FIN绑定生命周期 |
| 4 | `udp_bind_lifetime` | 秒 | UDP绑定生命周期 |
| 5 | `tcp_keep_alive` | 秒 | TCP保持连接 |
| 6 | `udp_keep_alive` | 秒 | UDP保持连接 |
| 7 | `set_nf_update_toggle` | 0/1 | nf更新开关 ← **turboacc误用** |
| 8 | `set_ipv6_toggle` | 0/1 | IPv6开关 |
| 9 | `set_guest_toggle` | 0/1 | Guest网络开关 |
| 10 | `set_dscp_toggle` | 0/1 | DSCP标记开关 |
| 11 | `bind_rate_setting` | 1-30 | **PPE绑定速率** ← turboacc本应用这个 |
| 12 | `set_macvlan_support` | 0/1 | MACVLAN支持 |

## turboacc bug 关联（作为 `echo "11 30"` 的使用参考）

`package/mtk/applications/luci-app-turboacc-mtk/root/etc/init.d/turboacc` 中有一行：

```sh
config_get "fastpath_mh_eth_hnat_bind_rate" "config" "fastpath_mh_eth_hnat_bind_rate" "30"
echo "7 $fastpath_mh_eth_hnat_bind_rate" > "$hnat_path/hnat_setting"
```

命令号 7 是 `set_nf_update_toggle`，只接受 0/1。bind_rate 默认值 30 会使内核打印 `input error`，PPE 绑定速率永远不生效。应改为 `echo "11 $fastpath_mh_eth_hnat_bind_rate"`。

## 参考

- 内核 dispatch 代码：`hnat_debugfs.c:2024` `(*cr_set_func[arg0])(arg1)`
- 函数表定义：`hnat_debugfs.c:953-961` `cr_set_func[]`
