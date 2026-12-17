// SPDX-License-Identifier: GPL-2.0
/*
 * x96-poweroff - proper poweroff for Amlogic SC2/S4 boxes
 *
 * Vendor firmware implements PSCI SYSTEM_OFF as DDR self-refresh on some
 * Amlogic SoCs.  The vendor kernel avoids a hang on the next power key by:
 *   1. taking secondary CPUs down through PSCI CPU_OFF;
 *   2. setting the firmware shutdown flag (SMC 0x82000042, arg 1);
 *   3. issuing PSCI SYSTEM_OFF.
 *
 * This module does steps 1 and 2; the built-in PSCI driver does step 3.
 */
#include <linux/module.h>
#include <linux/kernel.h>
#include <linux/cpuhplock.h>
#include <linux/reboot.h>
#include <linux/arm-smccc.h>

#define AML_SMC_SET_POWEROFF_FLAG	0x82000042UL

static struct sys_off_handler *prep_handler;
static struct sys_off_handler *off_handler;

static int x96_poweroff_prepare(struct sys_off_data *data)
{
	unsigned int cpu;
	int ret;

	for_each_online_cpu(cpu) {
		if (cpu == 0)
			continue;
		ret = remove_cpu(cpu);
		if (ret)
			pr_warn("x96-poweroff: failed to offline CPU%u: %d\n", cpu, ret);
		else
			pr_info("x96-poweroff: CPU%u offline\n", cpu);
	}

	return NOTIFY_DONE;
}

static int x96_poweroff(struct sys_off_data *data)
{
	struct arm_smccc_res res;

	arm_smccc_smc(AML_SMC_SET_POWEROFF_FLAG, 1, 0, 0, 0, 0, 0, 0, &res);
	pr_info("x96-poweroff: shutdown flag set, ret=%ld\n", (long)res.a0);

	return NOTIFY_DONE;
}

static int __init x96_poweroff_init(void)
{
	prep_handler = register_sys_off_handler(SYS_OFF_MODE_POWER_OFF_PREPARE,
						SYS_OFF_PRIO_DEFAULT,
						x96_poweroff_prepare, NULL);
	if (IS_ERR(prep_handler))
		return PTR_ERR(prep_handler);

	off_handler = register_sys_off_handler(SYS_OFF_MODE_POWER_OFF,
					       SYS_OFF_PRIO_HIGH,
					       x96_poweroff, NULL);
	if (IS_ERR(off_handler)) {
		int ret = PTR_ERR(off_handler);

		unregister_sys_off_handler(prep_handler);
		prep_handler = NULL;
		return ret;
	}

	pr_info("x96-poweroff: registered\n");
	return 0;
}

static void __exit x96_poweroff_exit(void)
{
	if (!IS_ERR_OR_NULL(off_handler))
		unregister_sys_off_handler(off_handler);
	if (!IS_ERR_OR_NULL(prep_handler))
		unregister_sys_off_handler(prep_handler);
}

module_init(x96_poweroff_init);
module_exit(x96_poweroff_exit);

MODULE_DESCRIPTION("Proper poweroff for Amlogic SC2/S4 (SMC shutdown flag + CPU off)");
MODULE_LICENSE("GPL");
