DVT_OBJ_PATH := $(PARENT_DIR)/dvt


obj_dvt += \
        $(DVT_OBJ_PATH)/mdvt.o

# ECR-v11-115: SYSDVT 配置变量名与 Kconfig 展开名 CONFIG_SYSDVT 对齐
ifeq ($(CONFIG_SYSDVT), y)
obj_dvt += \
        $(DVT_OBJ_PATH)/framework_dvt.o\
        $(DVT_OBJ_PATH)/wrap_dvt.o\
        $(DVT_OBJ_PATH)/apps_dvt.o\
        $(DVT_OBJ_PATH)/lp_dvt.o\
        $(DVT_OBJ_PATH)/txcmdsu_dvt.o\
        $(DVT_OBJ_PATH)/mucop_dvt.o\
        $(DVT_OBJ_PATH)/mdvt.o \
	$(DVT_OBJ_PATH)/sdo_admctrl_dvt.o \
	$(DVT_OBJ_PATH)/sdo_admctrl_dvt_setting.o
endif

ifeq ($(CONFIG_VERIFICATION_MODE),y)
obj_dvt += \
        $(DVT_OBJ_PATH)/verification_mode.o
endif

ifeq ($(CONFIG_PRE_CFG_SUPPORT),y)
obj_dvt += \
        $(DVT_OBJ_PATH)/pre_cfg.o
endif
