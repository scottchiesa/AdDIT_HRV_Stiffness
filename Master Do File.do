************************************************************************************************************************************************
*****************************************************************AdDIT HRV and AS Paper*********************************************************
******************************************************Authors: Daniela Frampton and Scott Chiesa************************************************
***********************************************************************2023 and 2026************************************************************
************************************************************************************************************************************************

version 19
clear all
macro drop _all
set more off
set maxvar 10000

*********************PREPARING ALSPAC DATASET FOR ANALYSIS********************

cd "Y:\AdDIT\HRV\New Analyses"
use "ALSPAC Full Dataset.dta", clear

//Blood Pressure//

rename sbppwa sbp
rename dbppwa dbp 

gen pp = sbp - dbp 
gen map = dbp + (pp/3)

//PWV//

rename pwvfemdirect pwv

sort pwv 
replace pwv = "4.5" if pwv ==".4.5"
replace pwv = "5.8" if pwv == "5..8"
destring pwv, replace

//Carotid PWV//

gen Dd = (rbldc123+lbldc123)/2
gen Ds = (rpkdc123+lpkdc123)/2
gen dD = (Ds - Dd) / 1000
gen Dd_m = Dd / 1000
gen pp_pa = pp * 133.322

gen car_pwv = sqrt((Dd_m * pp_pa) / (2 * 1050 * dD))

//Beta Stiffness//

gen beta = ((ln(sbp/dbp))/((Ds/Dd)-1))-(ln(dbp/100))
drop if beta < 0

//Sex//

rename kz021 sex
tab sex
replace sex = . if sex <0

//Heart Rate//

rename brshr hr

//HRV//

rename brstdhrv SDNN
rename brstdhrv2 RMSSD
rename brstdhrv3 TI

//Covariates//

//hist waistcirm //these data positively skewed//
//hist bmi //these data positively skewed//
rename LDLmmolL ldl 
//hist ldl
rename HDLmmolL hdl
//hist hdl
rename glucosemmolL glucose 
//hist glucose
rename TRIGmmolL trig

sort CRPmgL
replace CRPmgL = "0.05" if CRPmgL == "<0.1"
destring CRPmgL, replace 
rename CRPmgL crp

//Prepare cohort and ID variables for merging with AdDIT data//
gen cohort = 1

rename cidB4049 barcode
tostring barcode, replace

keep cohort barcode age sex ht wt bmi waistcirm sbp dbp pp map hr ldl hdl glucose trig crp pwv car_pwv beta SDNN RMSSD TI 

drop if SDNN == .

save "ALSPAC_cleaned.dta", replace 


*****************PREPARING ADDIT DATASET FOR ANALYSIS****************************

//AdDIT Main Data File//

use "AdDIT Follow-Up Main.dta", clear

drop in 292/628 	//empty rows of missing values//

//Merge bloods//

merge m:1 barcode using "AdDIT Follow-Up Bloods.dta"
drop _merge
save "AdDIT Main and bloods.dta",replace

//AdDIT HRV Data File

use"AdDIT Follow-Up HRV.dta",clear 
rename Study_ID barcode
save "AdDIT follow up HRV barcode.dta", replace

//Merge with Main//

use "AdDIT Main and bloods.dta", clear 
merge m:1 barcode using "AdDIT follow up HRV barcode.dta"

//drop _merge if _merge <3 come back to this//
drop _merge


//Prepare cohort and ID variables for merging with ALSPAC data//

gen cohort = 0

save "AdDIT Main combined.dta", replace

//Sex//

replace sex = "1" if sex == "M"
replace sex = "2" if sex == "F"
destring sex, replace

//Blood Pressure//

gen sbp = (rsbp_ave + lsbp_ave)/2
gen dbp = (rdbp_ave + ldbp_ave)/2

gen pp = (rpp_ave + lpp_ave)/2
gen map = (rmap_ave + lmap_ave)/2

//Aortic PWV//

rename pwv_ave pwv

//Carotid PWV//

gen Dd = (rdd_ave+ldd_ave)/2
gen Ds = (rds_ave+lds_ave)/2
gen dD = (Ds - Dd) / 1000
gen Dd_m = Dd / 1000
gen pp_pa = pp * 133.322

gen car_pwv = sqrt((Dd_m * pp_pa) / (2 * 1050 * dD))

//Beta//

gen beta = ((ln(sbp/dbp))/((Ds/Dd)-1))-(ln(dbp/100))
drop if beta < 0

//HRV//

rename Triangular_index TI

//Covariates//

rename wc waistcirm

//hist bmi //these data positively skewed//

rename ldlchol ldl 
//hist ldl

rename hdlchol hdl
//hist hdl

rename trigl trig

rename Mean_HR hr

rename blood_gluc glucose

rename Age age

**** alse merge hba1c ******

keep cohort barcode age sex ht wt bmi waistcirm sbp dbp pp map hr ldl hdl trig pwv car_pwv beta SDNN RMSSD TI 

save "AdDIT_cleaned.dta", replace 

****Add CRP****

import excel "addit_crp.xlsx", firstrow clear 
save "addit_crp", replace

use "AdDIT_cleaned.dta", clear
merge m:m barcode using "addit_crp"
replace crp = "0" if crp == "<0.182"
destring crp, replace

save "AdDIT_cleaned.dta", replace 

*******************APPENDING DATASET FOR MASTER DATASET****************************

append using "ALSPAC_cleaned.dta"

order cohort

**** Dropping people with No HRV or PWV data****

drop if SDNN == .
drop if pwv == .

save "Master_dataset.dta", replace

*********Participant Characteristics***************

tab sex if cohort==1
tab sex if cohort==0

foreach var of varlist(age sex ht bmi waistcirm sbp dbp pp map hr hdl ldl glucose trig crp pwv beta SDNN RMSSD TI) {
	reg `var' i.cohort if pwv !=. & SDNN != .
	margins i.cohort
	}

******Standardise Exposures*******

zscore sbp dbp pp map pwv car_pw beta hr SDNN RMSSD TI

******INTERACTIONS*******

foreach outcome of varlist(z_sbp z_dbp z_pp z_map z_pwv z_car_pwv z_beta) {
	foreach exposure of varlist(z_SDNN z_RMSSD z_TI) {
		regress `outcome' c.`exposure'##i.cohort i.sex age bmi
	}
}

**Graphing Interactions**

foreach outcome of varlist(pwv car_pwv){
	foreach exposure of varlist(z_hr z_SDNN z_RMSSD z_TI) {
		regress `outcome' c.`exposure'##i.cohort age i.sex bmi map
		margins, at(`exposure'=(-3(1)3) cohort=(0 1)) vsquish
		marginsplot
		graph export `exposure'_`outcome'.jpg, replace
	}
}