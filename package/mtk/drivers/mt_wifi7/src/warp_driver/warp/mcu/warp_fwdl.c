/*
 ***************************************************************************
 * MediaTek Inc.
 *
 * All rights reserved. source code is an unpublished work and the
 * use of a copyright notice does not imply otherwise. This source code
 * contains confidential trade secret material of MediaTek. Any attempt
 * or participation in deciphering, decoding, reverse engineering or in any
 * way altering the source code is stricitly prohibited, unless the prior
 * written consent of MediaTek, Inc. is obtained.
 ***************************************************************************

	Module Name: wifi_offload
	warp_fwdl.c
*/

/*
 * ECR 变更索引:
 * - ECR-v11-092: warp_fw_init 的固件名缓冲区容量取自 WARP_CHIP_SET 的编译期长度,
 *   固件名拼接改为有界写入.
 * - ECR-v11-120: 固件镜像 tailer/region 长度校验, 请求/释放配对与 region 初始化/清理失败处理, device node 引用释放, fwdl_clear 判空, 固件准备失败返回错误
 */

#include "warp.h"
#include "warp_hw.h"
#include <linux/firmware.h>

#define WOCPU_DATA_DEV_NODE "mediatek,wocpu_data"
#define WOCPU_BOOT_DEV_NODE "mediatek,wocpu_boot"
#define FW_DL_TIMEOUT		((3000 * HZ)/1000)	/* system ticks -- 100 ms*/

/*
 * WARP_CHIP_SET 由 Makefile 以字符串字面量传入, sizeof 得字符数加结尾零.
 * 未传入时给 1, 使函数仍能编过并走 err_out;
 * 传入时 chip_name 的容量随芯片名长度自动确定.
 */
#ifdef WARP_CHIP_SET
#define WARP_FW_CHIP_NAME_MAX	sizeof(WARP_CHIP_SET)
#else
#define WARP_FW_CHIP_NAME_MAX	1
#endif

struct fw_dl_buf {
	u8 *img_ptr;
	u32 img_dest_addr;
	u32 img_size;
	u8 feature_set;
	/* decompress features are supported in CONNAC */
	u32 decomp_crc;
	u32 decomp_img_size;
	u32 decomp_block_size;
};


struct wo_fwdl_host_mode_ctrl *wo_host_exist = NULL;
EXPORT_SYMBOL(wo_host_exist);

static void img_get_8bit(u8 *dest, u8 **src, u32 cnt)
{
	u32 i;

	for (i = 0; i < cnt; i++) {
		dest[i] = *(*src + i);
	}

	*src += cnt;
}

static void img_get_32bit(u32 *dest, u8 **src, u32 cnt)
{
	u32 i;

	for (i = 0; i < cnt; i++) {
		dest[i] = (u32)((*(*src + (i * 4) + 3) << 24) |
						   (*(*src + (i * 4) + 2) << 16) |
						   (*(*src + (i * 4) + 1) <<  8) |
						   (*(*src + (i * 4))     <<  0));
	}

	*src += cnt * 4;
}

static int get_region_info(struct fwdl_region *region, const char *compat, u8 dts_idx)
{
	struct device_node *node;
	struct resource res;
	int rc;

	node = of_find_compatible_node(NULL, NULL, compat);
	if (!node) {
		warp_dbg(WARP_DBG_ERR,
		"%s(!node): wed_idx = %d, base_addr = 0x%p, size = 0x%x, "
		"res.start = 0x%llx, shared:%d\n",
		__func__, dts_idx, region->base_addr, region->size,
		region->base_addr_pa, region->shared);
		return -1;
	}
	rc = of_address_to_resource(node, dts_idx, &res);
	if (rc){
		warp_dbg(WARP_DBG_ERR,
		"%s(rc = %d): wed_idx = %d, base_addr = 0x%p, size = 0x%x, "
		"res.start = 0x%llx, shared:%d\n",
		__func__, rc, dts_idx, region->base_addr, region->size,
		region->base_addr_pa, region->shared);
		/* ECR-v11-120: 释放 device node 引用 */
		of_node_put(node);
		return -1;
	}
	region->base_addr = ioremap(res.start, resource_size(&res));
	/* ECR-v11-120: ioremap 失败返回错误, 由调用方清理已映射 region */
	if (!region->base_addr) {
		warp_dbg(WARP_DBG_ERR, "%s(): ioremap fail\n", __func__);
		of_node_put(node);
		return -1;
	}
	region->base_addr_pa = res.start;
	region->size = resource_size(&res);
	of_property_read_u32_index(node, "shared", 0, &region->shared);

	warp_dbg(WARP_DBG_INF,
		"%s(): wed_idx = %d, base_addr = 0x%p, size = 0x%x, "
		"res.start = 0x%llx, shared:%d\n",
		__func__, dts_idx, region->base_addr, region->size,
		region->base_addr_pa, region->shared);

	/* ECR-v11-120: 释放 device node 引用 */
	of_node_put(node);
	return 0;
}

static void warp_fwdl_unmap_regions(struct warp_fwdl_ctrl *ctrl)
{
	int i;

	/* ECR-v11-120: 初始化失败时释放已建立的 iomap */
	for (i = 0; i < MAX_REGION_SIZE; i++) {
		if (ctrl->region[i].base_addr) {
			iounmap(ctrl->region[i].base_addr);
			ctrl->region[i].base_addr = NULL;
		}
	}
	if (ctrl->boot_setting.base_addr) {
		iounmap(ctrl->boot_setting.base_addr);
		ctrl->boot_setting.base_addr = NULL;
	}
}

static int warp_fwdl_ctrl_init_mcu_mode(struct warp_fwdl_ctrl *ctrl, u8 wed_idx)
{
	int ret;
	u8 dts_idx = wed_idx;

	/* for backward compatible */
	warp_get_dts_idx(&dts_idx);

	ret = get_region_info(&ctrl->region[0], warp_get_wo_emi_node(wed_idx), 0);
	if (ret) {
		warp_dbg(WARP_DBG_OFF, "warp_get_wo_emi_node fail\n");
		goto err;
	}

	ret = get_region_info(&ctrl->region[1], warp_get_wo_ilm_node(wed_idx), dts_idx);
	if (ret) {
		warp_dbg(WARP_DBG_OFF, "warp_get_wo_ilm_node fail\n");
		goto err;
	}

	ret = get_region_info(&ctrl->region[2], WOCPU_DATA_DEV_NODE, 0);
	if (ret) {
		warp_dbg(WARP_DBG_OFF, "WOCPU_DATA_DEV_NODE fail\n");
		goto err;
	}

	ret = get_region_info(&ctrl->boot_setting, WOCPU_BOOT_DEV_NODE, wed_idx);
	if (ret) {
		warp_dbg(WARP_DBG_OFF, "WOCPU_BOOT_DEV_NODE fail\n");
		goto err;
	}

	return 0;
err:
	warp_fwdl_unmap_regions(ctrl);
	return ret;
}

static int warp_fwdl_ctrl_init_host_mode(struct warp_fwdl_ctrl *ctrl, u8 wed_idx)
{
	ctrl->wo_host_exist = &wo_host_exist;
	return 0;
}

static int warp_fwdl_write_wed_idx_mcu_mode(struct warp_fwdl_ctrl *ctrl,
		struct wed_entry *wed, u8 wed_idx)
{
	warp_dummy_cr_set(wed, WED_DUMMY_CR_FWDL, wed_idx + 1);
	return 0;
}

static int warp_fwdl_write_wed_idx_host_mode(struct warp_fwdl_ctrl *ctrl,
		struct wed_entry *wed, u8 wed_idx)
{
	int ret = 0;
	struct wo_fwdl_host_mode_ctrl *wo_host_exist = NULL;;

	if (ctrl == NULL) {
		ret = -1;
		warp_dbg(WARP_DBG_OFF, "%s(): invalid ctrl pointer [%p]\n", __func__,
			 ctrl);
		goto err_out;
	}

	if (*ctrl->wo_host_exist == NULL) {
		ret = -1;
		warp_dbg(WARP_DBG_OFF, "%s(): invalid host pointer [%p]\n", __func__,
			 *ctrl->wo_host_exist);
		goto err_out;
	}

	wo_host_exist = *ctrl->wo_host_exist;
	wo_host_exist->wed_idx = wed_idx;
	warp_dbg(WARP_DBG_OFF, "%s(): wed_idx = %d\n", __func__,
		 wo_host_exist->wed_idx);

err_out:
	return ret;
}

static int warp_fw_init(struct warp_entry *warp)
{
	const struct firmware *fw_entry;
	int ret = -1;
	struct platform_device *pdev = warp->wed.pdev;
	struct warp_fwdl_ctrl *ctrl = &warp->woif.fwdl_ctrl;
	char chip_name[WARP_FW_CHIP_NAME_MAX] = {0};
	/* 预留量按格式串的最坏展开算, 改动格式串时须同步这里的增量 */
	char bin_name[WARP_FW_CHIP_NAME_MAX + 32] = {0};

#ifdef WARP_CHIP_SET
	u32 chip_len = strlen(WARP_CHIP_SET);
	u32 name_len;

	memcpy(chip_name, WARP_CHIP_SET, chip_len);

	if (warp->wed.ver == 2 && warp->wed.sub_ver == 0) {
		name_len = chip_len;
		memcpy(bin_name, chip_name, name_len);
	} else {
		/* 跳过芯片名前两个字符, 例如 mt7988 取 7988;
		 * 芯片名不足三字符时无法拼出有效固件名, 走 err_out */
		if (chip_len <= 2)
			goto err_out;
		name_len = chip_len - 2;
		memcpy(bin_name, &chip_name[2], name_len);
	}

	snprintf(&bin_name[name_len], sizeof(bin_name) - name_len,
		 "_WOCPU%d_RAM_CODE_release.bin", warp->idx);
#else
	goto err_out;
#endif

	warp_dbg(WARP_DBG_INF,
		"loading %s from /lib/firmware/!\n", bin_name);

	/*  surpress warning message */
	if (request_firmware_direct(&fw_entry, bin_name, &pdev->dev) != 0) {
#ifdef CONFIG_WARP_WO_EMBEDDED_LOAD
		warp_dbg(WARP_DBG_OFF,
			"%s:fw not available(/lib/firmware/%s), loading embedded version!\n",
			__func__, bin_name);

		ctrl->bin_size = warp_get_wo_bin_size(warp->idx);
		ctrl->bin_mode = WO_FW_EMBEDDED;
#else
		warp_dbg(WARP_DBG_OFF,
				 "%s:fw not available(/lib/firmware/%s)!\n", __func__, bin_name);

		goto err_out;
#endif	/* CONFIG_WARP_WO_EMBEDDED_LOAD */
	} else {
		ctrl->bin_size = fw_entry->size;
		ctrl->bin_mode = WO_FW_BIN;
	}

	ctrl->bin_ptr = (u8 *)kmalloc(ctrl->bin_size, GFP_KERNEL);
	if (ctrl->bin_ptr) {
		memset(ctrl->bin_ptr, 0, ctrl->bin_size);

#ifdef CONFIG_WARP_WO_EMBEDDED_LOAD
		if (ctrl->bin_mode == WO_FW_EMBEDDED) {
			memcpy(ctrl->bin_ptr,
				warp_get_wo_bin_ptr(warp->idx), ctrl->bin_size);
		} else
#endif	/* CONFIG_WARP_WO_EMBEDDED_LOAD */
		{
			memcpy(ctrl->bin_ptr, fw_entry->data, ctrl->bin_size);
			release_firmware(fw_entry);
		}

		ret = 0;
	} else {
		warp_dbg(WARP_DBG_ERR,
			"%s:allocate memory for firmware failed!\n", __func__);
		/* ECR-v11-120: kmalloc 失败时释放已获取的固件 */
		if (ctrl->bin_mode == WO_FW_BIN)
			release_firmware(fw_entry);
		goto err_out;
	}

err_out:
	return ret;
}

static int warp_fwdl_mcu_mode(struct warp_fwdl_ctrl *ctrl, struct wed_entry *wed, u8 wed_idx)
{
	u8 *img_ptr = NULL, fw_info_str[50] = {0};
	u8 *img_ptr_tail = NULL;
	struct fw_info_t *fw_info = &ctrl->fw_info;
	u32 num_of_region = 0, i, offset = 0;
	static u8 shared_dl_flag[MAX_REGION_SIZE] = {0};

	warp_dbg(WARP_DBG_INF, "%s(): mcu mode, need fwdl\n", __func__);

	if (warp_fw_init(wed->warp) == 0) {
		if (ctrl->bin_size < FW_V3_COMMON_TAILER_SIZE) {
			warp_dbg(WARP_DBG_ERR, "%s(): invalid bin size:%u\n", __func__, ctrl->bin_size);
			goto err;
		}
		img_ptr_tail = ctrl->bin_ptr + ctrl->bin_size;

		img_ptr = img_ptr_tail - FW_V3_COMMON_TAILER_SIZE;

		img_get_8bit(&fw_info->chip_id, &img_ptr, sizeof(fw_info->chip_id));
		img_get_8bit(&fw_info->eco_ver, &img_ptr, sizeof(fw_info->eco_ver));
		img_get_8bit(&fw_info->num_of_region, &img_ptr, sizeof(fw_info->num_of_region));
		img_get_8bit(&fw_info->format_ver, &img_ptr, sizeof(fw_info->format_ver));
		img_get_8bit(&fw_info->format_flag, &img_ptr, sizeof(fw_info->format_flag));
		img_ptr += 2; /* bypass reserved field */
		img_get_8bit(fw_info->ram_ver, &img_ptr, sizeof(fw_info->ram_ver));
		img_get_8bit(fw_info->ram_built_date, &img_ptr, sizeof(fw_info->ram_built_date));
		img_get_32bit(&fw_info->crc, &img_ptr, 1);

		num_of_region = fw_info->num_of_region;
		/* ECR-v11-120: 校验 region 数量与镜像尾部空间 */
		if (num_of_region == 0 || num_of_region > MAX_REGION_SIZE ||
		    ctrl->bin_size < FW_V3_COMMON_TAILER_SIZE +
				     num_of_region * FW_V3_REGION_TAILER_SIZE) {
			warp_dbg(WARP_DBG_ERR, "%s(): invalid region num:%u or bin size:%u\n",
				 __func__, num_of_region, ctrl->bin_size);
			goto err;
		}

		warp_dbg(WARP_DBG_OFF, "########## WO Firmware ##########\n");
		warp_dbg(WARP_DBG_OFF, "Chip ID: 0x%04x\n", fw_info->chip_id);
		warp_dbg(WARP_DBG_OFF, "ECO version:%d\n", fw_info->eco_ver);
		fw_info_str[0] = '\0';
		for (i = 0 ; i < sizeof(fw_info->ram_ver) ; i++)
			strncat(fw_info_str, fw_info->ram_ver+i, sizeof(u8));
		warp_dbg(WARP_DBG_OFF, "Version: %s\n", fw_info_str);
		fw_info_str[0] = '\0';
		for (i = 0 ; i < sizeof(fw_info->ram_built_date) ; i++)
			strncat(fw_info_str, fw_info->ram_built_date+i, sizeof(u8));
		warp_dbg(WARP_DBG_OFF, "Build date: %s\n", fw_info_str);
		warp_dbg(WARP_DBG_OFF, "Total region:%d\n", fw_info->num_of_region);
		warp_dbg(WARP_DBG_OFF, "#################################\n");

		for (i = 0; i < num_of_region; i++) {
			struct fw_dl_buf region_info = {0};
			struct fwdl_region *region = NULL;
			u32 dl_addr = 0, dl_len = 0, decomp_crc= 0, decomp_len = 0, decomp_block_size = 0;
			u8 dl_feature_set = 0;
			u8 j = 0;

			warp_dbg(WARP_DBG_OFF, "Parsing tailer region %d\n", i);

			img_ptr = img_ptr_tail - FW_V3_COMMON_TAILER_SIZE - (num_of_region - i) * FW_V3_REGION_TAILER_SIZE;
			img_get_32bit(&decomp_crc, &img_ptr, 1);
			warp_dbg(WARP_DBG_INF, "\tDecomp crc: 0x%x\n", decomp_crc);

			img_get_32bit(&decomp_len, &img_ptr, 1);
			warp_dbg(WARP_DBG_INF, "\tDecomp size: 0x%x\n", decomp_len);

			img_get_32bit(&decomp_block_size, &img_ptr, 1);
			warp_dbg(WARP_DBG_INF, "\tDecomp block size: 0x%x\n", decomp_block_size);

			img_ptr += 4; /* bypass reserved field */

			img_get_32bit(&dl_addr, &img_ptr, 1);
			warp_dbg(WARP_DBG_OFF, "\tTarget address: 0x%x\n", dl_addr);

			img_get_32bit(&dl_len, &img_ptr, 1);
			warp_dbg(WARP_DBG_OFF, "\tDownload size: %d\n", dl_len);

			if (dl_len > MAX_FWDL_SIZE) {
				warp_dbg(WARP_DBG_ERR, "\terror:wrong fwdl size:%d\n", dl_len);
				goto err;
			}
			img_get_8bit(&dl_feature_set, &img_ptr, 1);

			/* ECR-v11-120: 防止越界读取镜像, 先判 offset 防止减法下溢 */
			if (offset > ctrl->bin_size ||
			    dl_len > ctrl->bin_size - offset) {
				warp_dbg(WARP_DBG_ERR, "\terror:fwdl size:%u offset:%u bin_size:%u\n",
					 dl_len, offset, ctrl->bin_size);
				goto err;
			}

			for (j = 0; j < MAX_REGION_SIZE; j++) {
				region = &ctrl->region[j];

				if (!region->base_addr) {
					break;
				} else if (dl_addr == region->base_addr_pa) {
					/* ECR-v11-120: 校验目标 region 容量 */
					if (dl_len > region->size) {
						warp_dbg(WARP_DBG_ERR, "\terror:fwdl size:%u region size:%u\n",
							 dl_len, region->size);
						goto err;
					}
					if (!region->shared) {
						memcpy(region->base_addr, ctrl->bin_ptr + offset, dl_len);
					} else {
						if (!shared_dl_flag[i]) {
							memcpy(region->base_addr, ctrl->bin_ptr + offset, dl_len);
							shared_dl_flag[i] = true;
						}
					}
				}
			}

			region_info.img_dest_addr = dl_addr;
			region_info.img_size = dl_len;
			region_info.feature_set = dl_feature_set;
			region_info.decomp_crc = decomp_crc;
			region_info.decomp_img_size = decomp_len;
			region_info.decomp_block_size = decomp_block_size;
			region_info.img_ptr = ctrl->bin_ptr + offset;
			offset += dl_len;
		}

		warp_fwdl_write_start_address(ctrl, ctrl->region[0].base_addr_pa, wed_idx);
		warp_fwdl_reset(ctrl, 1, wed_idx);
	} else {
		/* ECR-v11-120: 固件准备失败时走统一失败出口, 释放 region 映射并返回错误 */
		warp_dbg(WARP_DBG_ERR, "[%s]Prepare firmware failed!\n", __func__);
		goto err;
	}
	
	return 0;
err:
	/* ECR-v11-120: 失败时释放固件缓冲并解除 region 映射 */
	if (ctrl->bin_ptr) {
		kfree(ctrl->bin_ptr);
		ctrl->bin_ptr = NULL;
	}
	warp_fwdl_unmap_regions(ctrl);
	return -1;
}

static int warp_fwdl_host_mode(struct warp_fwdl_ctrl *ctrl, struct wed_entry *wed, u8 wed_idx)
{
	warp_dbg(WARP_DBG_OFF, "%s(): ko mode, don't need fwdl\n", __func__);
	return 0;
}

static int warp_fwdl_ready_check_mcu_mode(struct warp_fwdl_ctrl *ctrl,
		struct wed_entry *wed)
{
	int32_t ret = 0;
	u32 v = 0;
	unsigned long timeout = jiffies+FW_DL_TIMEOUT;
	warp_dbg(WARP_DBG_INF, "%s(): waiting for wocpu\n", __func__);
	do {
		warp_dummy_cr_get(wed, WED_DUMMY_CR_FWDL, &v);
	} while (v != 0 && !time_after(jiffies, timeout));

	if (v != 0) {
		warp_dbg(WARP_DBG_OFF, "\033[0;32;31m%s(): WO FW DL failed!\033[m\n", __func__);
		ret = -1;
	} else {
		warp_dbg(WARP_DBG_OFF, "%s(): wocpu is ready\n", __func__);
	}

	if (ctrl->bin_ptr) {
		kfree(ctrl->bin_ptr);
		ctrl->bin_ptr = NULL;
	}
	/*unmap */
	if (ctrl->region[0].base_addr) {
		iounmap(ctrl->region[0].base_addr);
		ctrl->region[0].base_addr = NULL;
	}

	if (ctrl->region[1].base_addr) {
		iounmap(ctrl->region[1].base_addr);
		ctrl->region[1].base_addr = NULL;
	}

	if (ctrl->region[2].base_addr) {
		iounmap(ctrl->region[2].base_addr);
		ctrl->region[2].base_addr = NULL;
	}
	return ret;
}

static int warp_fwdl_ready_check_host_mode(struct warp_fwdl_ctrl *ctrl,
		struct wed_entry *wed)
{
	struct wo_fwdl_host_mode_ctrl *wo_host_exist = *ctrl->wo_host_exist;
	complete(&wo_host_exist->fwdl_warp_notify_wo);
	wait_for_completion(&wo_host_exist->fwdl_wo_notify_warp);
	if (wo_host_exist->wed_idx != UNDEFINE_WED_IDX) {
		warp_dbg(WARP_DBG_OFF, "%s(): wed_idx should be 0xff instead of %d\n", __func__,
			 wo_host_exist->wed_idx);
		return -1;
	}
	warp_dbg(WARP_DBG_OFF, "%s(): wo get wed_idx, fwdl ready\n", __func__);

	return 0;
}

static int warp_fwdl_ctrl_deinit_mcu_mode(struct warp_fwdl_ctrl *ctrl) {

	memset(ctrl, 0, sizeof(struct warp_fwdl_ctrl));
	return 0;
}


static int warp_fwdl_ctrl_deinit_host_mode(struct warp_fwdl_ctrl *ctrl) {

	ctrl->wo_host_exist = NULL;
	return 0;
}

static int warp_fwdl_done_check_mcu_mode(struct warp_fwdl_ctrl *ctrl) {

	return (ctrl->boot_setting.base_addr != NULL) ? WARP_ALREADY_DONE_STATUS : 0;
}


static int warp_fwdl_done_check_host_mode(struct warp_fwdl_ctrl *ctrl) {

	return (ctrl->wo_host_exist != NULL) ? WARP_ALREADY_DONE_STATUS : 0;
}

static int warp_fwdl_clear_mcu_mode(struct warp_fwdl_ctrl *ctrl) {
	/* ECR-v11-120: 清理残留固件缓冲与 region 映射 */
	if (ctrl->bin_ptr) {
		kfree(ctrl->bin_ptr);
		ctrl->bin_ptr = NULL;
	}
	warp_fwdl_unmap_regions(ctrl);
	return 0;
}


static int warp_fwdl_clear_host_mode(struct warp_fwdl_ctrl *ctrl) {

	ctrl->wo_host_exist = NULL;
	return 0;
}





struct warp_fwdl_ops host_mode_fwdl_ops = {
	.init = warp_fwdl_ctrl_init_host_mode,
	.write_wed_idx = warp_fwdl_write_wed_idx_host_mode,
	.do_fwdl = warp_fwdl_host_mode,
	.fwdl_ready_check = warp_fwdl_ready_check_host_mode,
	.deinit = warp_fwdl_ctrl_deinit_host_mode,
	.fwdl_done_check = warp_fwdl_done_check_host_mode,
	.fwdl_clear = warp_fwdl_clear_host_mode,
};

struct warp_fwdl_ops mcu_mode_fwdl_ops = {
	.init = warp_fwdl_ctrl_init_mcu_mode,
	.write_wed_idx = warp_fwdl_write_wed_idx_mcu_mode,
	.do_fwdl = warp_fwdl_mcu_mode,
	.fwdl_ready_check = warp_fwdl_ready_check_mcu_mode,
	.deinit = warp_fwdl_ctrl_deinit_mcu_mode,
	.fwdl_done_check = warp_fwdl_done_check_mcu_mode,
	.fwdl_clear = warp_fwdl_clear_mcu_mode,
};

struct warp_fwdl_ops *fwdl_ops;



int warp_fwdl(struct warp_entry *warp)
{
	struct woif_entry *woif = &warp->woif;
	struct warp_fwdl_ctrl *ctrl = &woif->fwdl_ctrl;
	int ret = 0;

	if (IS_WO_HOST_MODE)
		fwdl_ops = &host_mode_fwdl_ops;
	else
		fwdl_ops = &mcu_mode_fwdl_ops;

	ret = fwdl_ops->fwdl_done_check(ctrl);
	if (ret != 0) {
		warp_dbg(WARP_DBG_ERR, "%s(): fwdl ctrl done check, no need to do again\n", __func__);
		goto end;
	}

	ret = fwdl_ops->init(ctrl, warp->idx);
	if (ret != 0) {
		warp_dbg(WARP_DBG_ERR, "%s(): fwdl ctrl init fail\n", __func__);
		goto end;
	}

	ret = fwdl_ops->write_wed_idx(ctrl, &warp->wed, warp->idx);
	if (ret != 0) {
		warp_dbg(WARP_DBG_ERR, "%s(): write wed_idx fail\n", __func__);
		goto end;
	}

	ret = fwdl_ops->do_fwdl(ctrl, &warp->wed, warp->idx);
	if (ret != 0) {
		warp_dbg(WARP_DBG_ERR, "%s(): fwdl fail\n", __func__);
		goto end;
	}

	ret = fwdl_ops->fwdl_ready_check(ctrl, &warp->wed);
	if (ret != 0) {
		warp_dbg(WARP_DBG_ERR, "%s(): fwdl_ready_check fail\n", __func__);
		goto end;
	}
end:
	return ret;
}

int warp_fwdl_clear(struct warp_entry *warp)
{
	struct woif_entry *woif = &warp->woif;
	struct warp_fwdl_ctrl *ctrl = &woif->fwdl_ctrl;

	/* ECR-v11-120: fwdl_ops 未初始化时跳过 */
	if (!fwdl_ops)
		return 0;
	return fwdl_ops->fwdl_clear(ctrl);
}

