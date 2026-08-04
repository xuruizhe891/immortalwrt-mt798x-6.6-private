# ATE Logan 小文件追溯

---

## 1. `test_dmac.c`（共 136 行）

```
   1  /*
   2   ***************************************************************************
   3   * MediaTek Inc.
   4   *
   5   * All rights reserved. source code is an unpublished work and the
   6   * use of a copyright notice does not imply otherwise. This source code
   7   * contains confidential trade secret material of MediaTek. Any attempt
   8   * or participation in deciphering, decoding, reverse engineering or in any
   9   * way altering the source code is stricitly prohibited, unless the prior
  10   * written consent of MediaTek, Inc. is obtained.
  11   ***************************************************************************
  12      Module Name:
  13      test_dmac.c
  14  
  15  */
  16  #include "rt_config.h"
  17  #include "test_mac.h"
  18  
  19  s_int32 mt_test_mac_backup_and_set_cr(
  20      struct test_wlan_info *winfos,
  21      struct test_bk_cr *bks,
  22      u_char band_idx)
  23  {
  24      struct _RTMP_CHIP_OP *ops = hc_get_chip_ops(winfos->hdev_ctrl);
  25      RTMP_ADAPTER *ad = NULL;
  26  
  27      /* Get adapter from jedi driver first */
  28      GET_PAD_FROM_NET_DEV(ad, winfos->net_dev);
  29      if (ad == NULL)
  30          return SERV_STATUS_HAL_MAC_INVALID_PAD;
  31  
  32      if (ops->backup_reg_before_ate)
  33          ops->backup_reg_before_ate(ad);
  34      else
  35          return SERV_STATUS_HAL_MAC_INVALID_CHIPOPS;
  36  
  37  
  38      return SERV_STATUS_SUCCESS;
  39  }
  40  
  41  s_int32 mt_test_mac_restore_cr(
  42      struct test_wlan_info *winfos,
  43      struct test_bk_cr *bks,
  44      u_char band_idx,
  45      u_char option)
  46  {
  47      s_int32 ret = SERV_STATUS_SUCCESS;
  48      struct _RTMP_CHIP_OP *ops = hc_get_chip_ops(winfos->hdev_ctrl);
  49      RTMP_ADAPTER *ad = NULL;
  50  
  51      /* Get adapter from jedi driver first */
  52      GET_PAD_FROM_NET_DEV(ad, winfos->net_dev);
  53      if (ad == NULL)
  54          return SERV_STATUS_HAL_MAC_INVALID_PAD;
  55  
  56      switch (option) {
  57      case RESTORE_ALL:
  58          if (ops->restore_reg_after_ate)
  59              ops->restore_reg_after_ate(ad);
  60          else
  61              ret = SERV_STATUS_HAL_MAC_INVALID_CHIPOPS;
  62          break;
  63      case RESTORE_TX:
  64          if (ops->restore_reg_during_ate)
  65              ops->restore_reg_during_ate(ad, band_idx);
  66          else
  67              ret = SERV_STATUS_HAL_MAC_INVALID_CHIPOPS;
  68          break;
  69      default:
  70          ret = SERV_STATUS_HAL_MAC_INVALID_CHIPOPS;
  71      }
  72  
  73      return SERV_STATUS_SUCCESS;
  74  }
  75  
  76  s_int32 mt_test_mac_set_ampdu_ba_limit(
  77      struct test_wlan_info *winfos,
  78      u_int8 wmm_idx,
  79      u_int8 agg_limit,
  80      u_char band_idx)
  81  {
  82      struct _RTMP_CHIP_OP *ops = hc_get_chip_ops(winfos->hdev_ctrl);
  83      RTMP_ADAPTER *ad = NULL;
  84  
  85      /* Get adapter from jedi driver first */
  86      GET_PAD_FROM_NET_DEV(ad, winfos->net_dev);
  87      if (ad == NULL)
  88          return SERV_STATUS_HAL_MAC_INVALID_PAD;
  89  
  90      if (ops->set_ba_limit)
  91          ops->set_ba_limit(ad, wmm_idx, agg_limit, band_idx);
  92      else
  93          return SERV_STATUS_HAL_MAC_INVALID_CHIPOPS;
  94  
  95      return SERV_STATUS_SUCCESS;
  96  }
  97  
  98  s_int32 mt_test_mac_set_sta_pause_cr(
  99      struct test_wlan_info *winfos)
 100  {
 101      RTMP_ADAPTER *ad = NULL;
 102      struct _RTMP_CHIP_OP *ops = hc_get_chip_ops(winfos->hdev_ctrl);
 103  
 104      /* Get adapter from jedi driver first */
 105      GET_PAD_FROM_NET_DEV(ad, winfos->net_dev);
 106      if (ad == NULL)
 107          return SERV_STATUS_HAL_MAC_INVALID_PAD;
 108  
 109      if (ops->pause_ac_queue)
 110          ops->pause_ac_queue(ad, 0xf);
 111      else
 112          return SERV_STATUS_HAL_MAC_INVALID_CHIPOPS;
 113  
 114      return SERV_STATUS_SUCCESS;
 115  }
 116  
 117  s_int32 mt_test_mac_set_ifs_cr(
 118      struct test_wlan_info *winfos,
 119      struct test_configuration *configs,
 120      u_char band_idx)
 121  {
 122      RTMP_ADAPTER *ad = NULL;
 123      struct _RTMP_CHIP_OP *ops = hc_get_chip_ops(winfos->hdev_ctrl);
 124  
 125      /* Get adapter from jedi driver first */
 126      GET_PAD_FROM_NET_DEV(ad, winfos->net_dev);
 127      if (ad == NULL)
 128          return SERV_STATUS_HAL_MAC_INVALID_PAD;
 129  
 130      if (ops->set_ifs)
 131          ops->set_ifs(ad, band_idx);
 132      else
 133          return SERV_STATUS_HAL_MAC_INVALID_CHIPOPS;
 134  
 135      return SERV_STATUS_SUCCESS;
 136  }
```

---

## 2. `test_fmac.c`（共 17 行）

```
   1  /*
   2   ***************************************************************************
   3   * MediaTek Inc.
   4   *
   5   * All rights reserved. source code is an unpublished work and the
   6   * use of a copyright notice does not imply otherwise. This source code
   7   * contains confidential trade secret material of MediaTek. Any attempt
   8   * or participation in deciphering, decoding, reverse engineering or in any
   9   * way altering the source code is stricitly prohibited, unless the prior
10   * written consent of MediaTek, Inc. is obtained.
11   ***************************************************************************
12      Module Name:
13      test_fmac.c
14  
15  */
16  #include "rt_config.h"
17  #include "test_mac.h"
```

---

## 3. `sys_adaption_logan.c`（共 192 行）

```
   1  /*
   2   ***************************************************************************
   3   * MediaTek Inc.
   4   *
   5   * All rights reserved. source code is an unpublished work and the
   6   * use of a copyright notice does not imply otherwise. This source code
   7   * contains confidential trade secret material of MediaTek. Any attempt
   8   * or participation in deciphering, decoding, reverse engineering or in any
   9   * way altering the source code is stricitly prohibited, unless the prior
10   * written consent of MediaTek, Inc. is obtained.
11   ***************************************************************************
12  
13      Module Name:
14      sys_adaption_jedi.c
15  */
16  #include "rt_config.h"
17  #include "sys_adaption.h"
18  
19  s_int32 serv_dbg_lvl = SERV_DBG_LVL_WARN;
20  
21  /*****************************************************************************
22   *	Packet free related functions
23   *****************************************************************************/
24  void sys_ad_free_pkt(void *packet)
25  {
26      if (packet) {
27          dev_kfree_skb_any(SERV_PKT_TO_OSPKT(packet));
28          packet = NULL;
29      }
30  }
31  
32  /*****************************************************************************
33   *	OS memory allocate/manage/free related functions
34   *****************************************************************************/
35  s_int32 sys_ad_alloc_mem(u_char **mem, u_long size)
36  {
37      *mem = (pu_char) kmalloc(size, GFP_ATOMIC);
38  
39      if (*mem)
40          return SERV_STATUS_SUCCESS;
41      else
42          return SERV_STATUS_OSAL_SYS_FAIL;
43  }
44  
45  void sys_ad_free_mem(void *mem)
46  {
47      ASSERT(mem);
48      kfree(mem);
49  }
50  
51  void sys_ad_zero_mem(void *ptr, u_long length)
52  {
53      memset(ptr, 0, length);
54  }
55  
56  void sys_ad_set_mem(void *ptr, u_long length, u_char value)
57  {
58      memset(ptr, value, length);
59  }
60  
61  void sys_ad_move_mem(void *dest, void *src, u_long length)
62  {
63      memmove(dest, src, length);
64  }
65  
66  s_int32 sys_ad_cmp_mem(void *dest, void *src, u_long length)
67  {
68      return memcmp(dest, src, length);
69  }
70  
71  /*****************************************************************************
72   *	OS task create/manage/kill related functions
73   *****************************************************************************/
74  static inline s_int32 _sys_ad_kill_os_task(struct serv_os_task *task)
75  {
76      s_int32 ret = SERV_STATUS_OSAL_SYS_FAIL;
77  
78      if (task->kthread_task) {
79          if (kthread_stop(task->kthread_task) == 0) {
80              task->kthread_task = NULL;
81              ret = SERV_STATUS_SUCCESS;
82          } else {
83              SERV_LOG(SERV_DBG_CAT_TEST, SERV_DBG_LVL_WARN,
84                  ("%s kthread_task %s stop failed\n", __func__,
85                  task->task_name));
86          }
87      } else
88          SERV_LOG(SERV_DBG_CAT_TEST, SERV_DBG_LVL_WARN,
89              ("%s null kthread_task %s\n", __func__,
90              task->task_name));
91  
92      return ret;
93  }
94  
95  static inline s_int32 _sys_ad_attach_os_task(
96      IN struct serv_os_task *task, IN SERV_OS_TASK_CALLBACK fn,
97      IN u_long arg)
98  {
99      s_int32 status = SERV_STATUS_SUCCESS;
100  
101      task->task_killed = 0;
102  
103      if (task->kthread_task) {
104          SERV_LOG(SERV_DBG_CAT_TEST, SERV_DBG_LVL_ERROR,
105              ("%s non-null kthread_task %s\n", __func__,
106              task->task_name));
107          status = SERV_STATUS_OSAL_SYS_FAIL;
108          goto done;
109      }
110  
111      task->kthread_task = kthread_run((cast_fn) fn, (void *)arg,
112                      task->task_name);
113  
114      if (IS_ERR(task->kthread_task)) {
115          SERV_LOG(SERV_DBG_CAT_TEST, SERV_DBG_LVL_ERROR,
116              ("%s kthread_run %s err %ld\n", __func__,
117              task->task_name, PTR_ERR(task->kthread_task)));
118          task->kthread_task = NULL;
119          status = SERV_STATUS_OSAL_SYS_FAIL;
120          goto done;
121      }
122  
123  done:
124      SERV_LOG(SERV_DBG_CAT_TEST, SERV_DBG_LVL_TRACE,
125          ("%s %s end %d\n", __func__, task->task_name, status));
126  
127      return status;
128  }
129  
130  static inline s_int32 _sys_ad_init_os_task(
131      IN struct serv_os_task *task, IN char *task_name,
132      IN void *priv_winfos, IN void *priv_configs)
133  {
134      s_int32 len;
135  
136      ASSERT(task);
137      len = strlen(task_name);
138      len = len > (SERV_OS_TASK_NAME_LEN - 1)
139          ? (SERV_OS_TASK_NAME_LEN - 1) : len;
140      os_move_mem(&task->task_name[0], task_name, len);
141  
142      if (priv_winfos)
143          task->priv_winfos = priv_winfos;
144  
145      if (priv_configs)
146          task->priv_configs = priv_configs;
147  
148      init_waitqueue_head(&(task->kthread_q));
149  
150      return SERV_STATUS_SUCCESS;
151  }
152  
153  boolean _sys_ad_wait_os_task(
154      IN void *reserved, IN struct serv_os_task *task, IN s_int32 *status)
155  {
156      RTMP_WAIT_EVENT_INTERRUPTIBLE((*status), task);
157  
158      if ((task->task_killed == 1) || ((*status) != 0))
159          return FALSE;
160  
161      return TRUE;
162  }
163  
164  s_int32 sys_ad_kill_os_task(struct serv_os_task *task)
165  {
166      return _sys_ad_kill_os_task(task);
167  }
168  
169  s_int32 sys_ad_attach_os_task(
170      struct serv_os_task *task, SERV_OS_TASK_CALLBACK fn, u_long arg)
171  {
172      return _sys_ad_attach_os_task(task, fn, arg);
173  }
174  
175  s_int32 sys_ad_init_os_task(
176      struct serv_os_task *task, char *task_name,
177      void *priv_winfos, void *priv_configs)
178  {
179      return _sys_ad_init_os_task(task, task_name,
180                  priv_winfos, priv_configs);
181  }
182  
183  boolean sys_ad_wait_os_task(
184      void *reserved, struct serv_os_task *task, s_int32 *status)
185  {
186      return _sys_ad_wait_os_task(reserved, task, status);
187  }
188  
189  VOID sys_ad_wakeup_os_task(struct serv_os_task *task)
190  {
191      WAKE_UP(task);
192  }
```

---

> 生成时间：2026-07-11  
> 来源：`package/mtk/drivers/mt_wifi7/src/mt_wifi/ate/wlan_service/`
