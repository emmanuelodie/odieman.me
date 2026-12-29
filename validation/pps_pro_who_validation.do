* =============================================================================
* PPS Pro 4.1 and 4.2 - verification of WHO PPS indicators
* Tanga Regional Referral Hospital
* Stata 14 or later. All processing is local.
*
* 1. In PPS Pro 4.1, Share > Stata: select one survey, or All surveys for a
*    multi-round check. Download BOTH .dta files from the same selection.
* 2. Copy them into one local folder and rename the copies to
*       PPS_patients.dta
*       PPS_antimicrobials.dta
* 3. For each survey, Share > WHO workbook: download the CSV zip and extract
*       WHO_PPS_<survey_id>_Indication.csv
*    into the same folder. PPS Pro 4.1 Stata patients files now keep every
*    indication (n_indications, indication_2, …). The WHO Indication CSV remains
*    the independent source for hospital sign-off.
* 4. Set folder below, or cd to the folder, and run:
*       do pps_pro_who_validation.do
* 5. Optional automatic comparison: copy pps_pro_reported_template.csv to
*    pps_pro_reported.csv and enter PPS Pro values. For trends, copy
*    pps_pro_reported_trends_template.csv to pps_pro_reported_trends.csv.
*    Run this script again.
*
* PPS Pro settings: WHO AWaRe view and default guideline basis (assessed
* antibiotic prescriptions). Resolve Cleaning desk errors before export.
*
* PPS Pro writes native Stata 118 .dta files, not a generated Stata .do file.
* .dta codes:
*   Yes/No: 1 = Yes, 0 = No, . = unanswered
*   guideline_compliant: 1 = Yes, 0 = No, .a = not assessable, . = unanswered
*   aware: 1 Access, 2 Watch, 3 Reserve, 4 Not classified, 5 Not recommended
*   route: 1 Parenteral, 2 Oral, 3 Rectal, 4 Inhaled
*   indication: 1 CAI, 2 HAI, 3 SP1 (single dose), 4 SP2 (one day),
*               5 SP3 (>1 day), 6 MP, 7 Other, 8 Unknown, 9 SP duration unknown
*   treatment_type: 1 Empirical, 2 Targeted
* The separate survey CSV and REDCap CSV use text codes (Y/N, Access, P, SP3).
* =============================================================================

version 14
clear all
set more off
set linesize 160
set varabbrev off

* ----------------------------- USER SETTINGS ---------------------------------
local folder "."
local patients "PPS_patients.dta"
local antimicrobials "PPS_antimicrobials.dta"

* who   = require all WHO Indication CSV files (recommended for hospital sign-off)
* auto  = use WHO Indication CSV files if present for every survey;
*         otherwise use every indication stored in the Stata patients file
* stata = use every indication stored in the Stata patients file
local indication_source "auto"

* Leave blank to report the latest survey in the files.
local report_survey ""
* -----------------------------------------------------------------------------

cd "`folder'"
capture log close ppsval
log using "pps_validation.log", text replace name(ppsval)

display as text "PPS Pro 4.1/4.2 - WHO PPS verification"
display as text "Run: `c(current_date)' `c(current_time)'"
display as text "Confirm these are the intended hospital files and not simulated demo data."

confirm file "`patients'"
confirm file "`antimicrobials'"

tempfile pat abx ind units results wardresults trends

* -------------------------------- Patients -----------------------------------
use "`patients'", clear
local pf : char _dta[pps_file]
local pv : char _dta[pps_version]
if "`pf'" != "patients" | !inlist("`pv'","4.1","4.2") {
    display as error "`patients' must be the patients file exported by PPS Pro 4.1 or 4.2."
    exit 459
}
confirm variable record_id survey_id survey_date ward record_key patient_code ///
    on_antimicrobial indication reason_in_notes culture_taken stop_review_date ///
    guideline_compliant hospital_code facility

local has_allind = 0
capture confirm variable n_indications
if !_rc local has_allind = 1
capture confirm variable indication_2
if !_rc local has_allind = 1
local extra ""
foreach stub in n_indications indication_ diagnosis_ reason_in_notes_ culture_taken_ stop_review_date_ {
    capture unab v_`stub' : `stub'*
    if !_rc local extra "`extra' `v_`stub''"
}

foreach v in on_antimicrobial indication reason_in_notes culture_taken stop_review_date guideline_compliant survey_date {
    capture confirm numeric variable `v'
    if _rc {
        display as error "Patients: `v' is not numeric. Correct non-standard codes in PPS Pro and re-export."
        exit 459
    }
}
isid record_id

quietly count if survey_id == "" | missing(survey_date)
if r(N) > 0 {
    display as error "A patient has no survey ID or survey date."
    exit 459
}
foreach v in on_antimicrobial reason_in_notes culture_taken stop_review_date {
    quietly count if !missing(`v') & !inlist(`v', 0, 1)
    if r(N) > 0 {
        display as error "Unexpected code in `v'."
        exit 459
    }
}
quietly count if !missing(indication) & !inlist(indication, 1, 2, 3, 4, 5, 6, 7, 8, 9)
if r(N) > 0 {
    display as error "Unexpected indication code."
    exit 459
}

egen long hgroup = group(hospital_code facility), missing
quietly summarize hgroup, meanonly
if r(max) > 1 {
    display as error "More than one hospital is present. Analyse one hospital at a time."
    exit 459
}

keep record_id survey_id survey_date ward record_key patient_code on_antimicrobial ///
    indication reason_in_notes culture_taken stop_review_date `extra'

preserve
    keep survey_id survey_date
    duplicates drop
    isid survey_id
    sort survey_date survey_id
    generate int sid = _n
    tempfile smap
    save `smap'
restore
merge m:1 survey_id using `smap', assert(match) nogenerate
quietly summarize sid, meanonly
local NS = r(max)

forvalues s = 1/`NS' {
    quietly levelsof survey_id if sid == `s', local(sv_`s') clean
    quietly summarize survey_date if sid == `s', meanonly
    local date_`s' = r(mean)
}
local target = `NS'
if "`report_survey'" != "" {
    local target = 0
    forvalues s = 1/`NS' {
        if "`sv_`s''" == "`report_survey'" local target = `s'
    }
    if `target' == 0 {
        display as error "report_survey was not found."
        exit 459
    }
}
save `pat'

* ------------------------------ Antimicrobials -------------------------------
use "`antimicrobials'", clear
local af : char _dta[pps_file]
local av : char _dta[pps_version]
if "`af'" != "antimicrobials" | !inlist("`av'","4.1","4.2") {
    display as error "`antimicrobials' must be the antimicrobials file exported by PPS Pro 4.1 or 4.2."
    exit 459
}
confirm variable record_id survey_id ab_no antimicrobial atc aware route guideline_compliant treatment_type
local has_isab = 0
capture confirm variable is_antibiotic
if !_rc {
    local has_isab = 1
    capture confirm numeric variable is_antibiotic
    if _rc {
        display as error "Antimicrobials: is_antibiotic is not numeric. Re-export from PPS Pro 4.1."
        exit 459
    }
    quietly count if !missing(is_antibiotic) & !inlist(is_antibiotic, 0, 1)
    if r(N) > 0 {
        display as error "Unexpected is_antibiotic code."
        exit 459
    }
}
foreach v in aware route guideline_compliant treatment_type {
    capture confirm numeric variable `v'
    if _rc {
        display as error "Antimicrobials: `v' is not numeric. Correct non-standard codes and re-export."
        exit 459
    }
}
isid record_id ab_no

quietly count if !missing(aware) & !inlist(aware, 1, 2, 3, 4, 5)
if r(N) > 0 {
    display as error "Unexpected AWaRe code."
    exit 459
}
quietly count if !missing(route) & !inlist(route, 1, 2, 3, 4)
if r(N) > 0 {
    display as error "Unexpected route code."
    exit 459
}
quietly count if !missing(guideline_compliant) & !inlist(guideline_compliant, 0, 1) & guideline_compliant != .a
if r(N) > 0 {
    display as error "Unexpected guideline code."
    exit 459
}

if `has_isab' {
    keep record_id survey_id ab_no antimicrobial atc aware route guideline_compliant treatment_type is_antibiotic
}
else {
    keep record_id survey_id ab_no antimicrobial atc aware route guideline_compliant treatment_type
}
rename survey_id ab_survey_id
merge m:1 record_id using `pat', keepusing(survey_id survey_date ward sid on_antimicrobial) generate(link)
quietly count if link == 1
if r(N) > 0 {
    display as error "Antimicrobial rows have no matching patient. Export both files together."
    exit 459
}
drop if link == 2
drop link
quietly count if ab_survey_id != survey_id
if r(N) > 0 {
    display as error "Patient and antimicrobial files disagree on survey_id."
    exit 459
}
drop ab_survey_id

* WHO antibiotic scope: J01, intestinal antibiotics A07AA (excluding antifungals),
* and P01AB. PPS Pro also includes any medicine assigned an AWaRe category.
* is_antibiotic is written by PPS Pro 4.1: 1 = counted in the antibiotic denominators.
generate byte atc_ab = substr(atc, 1, 3) == "J01" | substr(atc, 1, 5) == "P01AB" | ///
    (substr(atc, 1, 5) == "A07AA" & !inlist(atc, "A07AA02", "A07AA03", "A07AA07"))
if `has_isab' {
    display as text "Using is_antibiotic from the PPS Pro antimicrobials file."
    generate byte included = is_antibiotic == 1
}
else {
    display as text "is_antibiotic is absent: included antibiotics are inferred from ATC and AWaRe."
    generate byte included = inlist(aware, 1, 2, 3, 5) | atc_ab
}
replace included = 0 if on_antimicrobial == 0

display as text _newline "EXPORT CHECK: antimicrobial rows by survey (1 = included antibiotic)"
tabulate sid included, missing
if `has_isab' {
    display as text "EXPORT CHECK: is_antibiotic by survey (0 = other antimicrobial, kept in the file)"
    tabulate sid is_antibiotic, missing
}

quietly count if on_antimicrobial == 0 & (inlist(aware, 1, 2, 3, 5) | atc_ab)
if r(N) > 0 {
    display as error "WARNING: " r(N) " antibiotic rows belong to patients marked not on antibiotics."
    display as error "Resolve these contradictions before signing off."
}
quietly count if included == 0 & on_antimicrobial != 0 & atc == ""
if r(N) > 0 {
    display as error "WARNING: " r(N) " unclassified rows have no ATC code and are not counted."
    display as error "Resolve these rows on the Cleaning desk and re-export before signing off."
}

generate byte g_yes = included & guideline_compliant == 1
generate byte g_no = included & guideline_compliant == 0
generate byte g_blank = included & missing(guideline_compliant) & guideline_compliant != .a

preserve
    keep if included
    collapse (sum) ab_count=included g_yes=g_yes g_no=g_no g_blank=g_blank, by(record_id)
    tempfile counts
    save `counts'
restore

preserve
    keep record_id atc_ab aware
    generate byte recorded_ab = atc_ab | inlist(aware, 1, 2, 3, 5)
    collapse (max) recorded_ab, by(record_id)
    tempfile recorded
    save `recorded'
restore
save `abx'

use `pat', clear
merge 1:1 record_id using `counts', keep(master match) nogenerate
merge 1:1 record_id using `recorded', keep(master match) nogenerate
foreach v in ab_count g_yes g_no g_blank recorded_ab {
    replace `v' = 0 if missing(`v')
}
save `pat', replace

* ------------------------------- Indications ---------------------------------
local found = 0
forvalues s = 1/`NS' {
    capture confirm file "WHO_PPS_`sv_`s''_Indication.csv"
    if !_rc local ++found
}
if !inlist("`indication_source'", "auto", "who", "stata") {
    display as error "indication_source must be auto, who or stata."
    exit 459
}
local use_who = 0
if "`indication_source'" == "who" {
    if `found' != `NS' {
        display as error "A required WHO Indication CSV is missing."
        exit 601
    }
    local use_who = 1
}
if "`indication_source'" == "auto" {
    if `found' == `NS' local use_who = 1
    if `found' > 0 & `found' < `NS' {
        display as error "WHO Indication CSV files exist for only some surveys. Supply all files."
        exit 601
    }
}

if `use_who' {
    display as text _newline "Indication source: WHO PPS Indication CSV files (all indications)."
    forvalues s = 1/`NS' {
        import delimited using "WHO_PPS_`sv_`s''_Indication.csv", varnames(1) ///
            encoding(utf8) case(preserve) bindquote(strict) clear
        confirm variable IndicationType SurgicalProphylaxisDuration ReasonInNotes ///
            CultureSampleTaken Odieman_StopReviewDate_Documented Odieman_RecordKey

        foreach v in IndicationType SurgicalProphylaxisDuration ReasonInNotes CultureSampleTaken ///
            Odieman_StopReviewDate_Documented Odieman_RecordKey {
            capture confirm numeric variable `v'
            if !_rc {
                quietly count if !missing(`v')
                if r(N) > 0 {
                    display as error "WHO Indication field `v' contains unexpected numeric values."
                    exit 459
                }
                drop `v'
                generate str1 `v' = ""
            }
        }
        quietly count if Odieman_RecordKey == ""
        if r(N) > 0 {
            display as error "WHO Indication file has blank Odieman_RecordKey values."
            display as error "Export the WHO file with the default hospital code so that record keys are retained."
            exit 459
        }

        generate str244 record_key = Odieman_RecordKey
        generate int sid = `s'
        preserve
            use `pat', clear
            keep if sid == `s'
            isid record_key
            keep record_id record_key survey_id survey_date ward sid on_antimicrobial recorded_ab
            tempfile pmap
            save `pmap'
        restore
        merge m:1 sid record_key using `pmap', keep(master match) generate(link)
        quietly count if link == 1
        if r(N) > 0 {
            display as error "WHO indications do not match patients for `sv_`s''. Use exports from the same frozen survey."
            exit 459
        }
        drop link

        quietly count if !inlist(IndicationType, "CAI", "HAI", "MP", "O", "UNK", "SP", "")
        if r(N) > 0 {
            display as error "Unexpected IndicationType in WHO Indication CSV."
            exit 459
        }
        generate byte ind_code = .
        replace ind_code = 1 if IndicationType == "CAI"
        replace ind_code = 2 if IndicationType == "HAI"
        replace ind_code = 6 if IndicationType == "MP"
        replace ind_code = 7 if IndicationType == "O"
        replace ind_code = 8 if IndicationType == "UNK"
        replace ind_code = 9 if IndicationType == "SP"
        replace ind_code = 3 if IndicationType == "SP" & SurgicalProphylaxisDuration == "SP1"
        replace ind_code = 4 if IndicationType == "SP" & SurgicalProphylaxisDuration == "SP2"
        replace ind_code = 5 if IndicationType == "SP" & SurgicalProphylaxisDuration == "SP3"

        generate byte i_reason = .
        replace i_reason = 1 if ReasonInNotes == "Y"
        replace i_reason = 0 if ReasonInNotes == "N"
        generate byte i_culture = .
        replace i_culture = 1 if CultureSampleTaken == "Y"
        replace i_culture = 0 if CultureSampleTaken == "N"
        generate byte i_stop = .
        replace i_stop = 1 if Odieman_StopReviewDate_Documented == "Y"
        replace i_stop = 0 if Odieman_StopReviewDate_Documented == "N"

        drop if on_antimicrobial == 0 & recorded_ab == 1
        keep record_id survey_id survey_date ward sid ind_code i_reason i_culture i_stop
        if `s' > 1 append using `ind'
        save `ind', replace
    }
}
else {
    use `pat', clear
    keep if on_antimicrobial == 1
    if `has_allind' {
        display as text _newline "Indication source: every indication stored in the Stata patients file."
        display as text "For hospital sign-off, WHO Indication CSV files remain the independent check."
        local MAXI = 1
        capture quietly summarize n_indications, meanonly
        if !_rc & !missing(r(max)) & r(max) > `MAXI' local MAXI = r(max)
        capture confirm variable indication_2
        if !_rc {
            forvalues i = 2/20 {
                capture confirm variable indication_`i'
                if !_rc local MAXI = max(`MAXI', `i')
            }
        }
        tempfile longind
        local first = 1
        forvalues i = 1/`MAXI' {
            use `pat', clear
            keep if on_antimicrobial == 1
            if `i' == 1 {
                generate byte ind_code = indication
                capture confirm variable reason_in_notes_1
                if !_rc generate byte i_reason = reason_in_notes_1
                else generate byte i_reason = reason_in_notes
                capture confirm variable culture_taken_1
                if !_rc generate byte i_culture = culture_taken_1
                else generate byte i_culture = culture_taken
                capture confirm variable stop_review_date_1
                if !_rc generate byte i_stop = stop_review_date_1
                else generate byte i_stop = stop_review_date
            }
            else {
                capture confirm variable indication_`i'
                if _rc continue
                generate byte ind_code = indication_`i'
                generate byte i_reason = reason_in_notes_`i'
                generate byte i_culture = culture_taken_`i'
                generate byte i_stop = stop_review_date_`i'
                drop if missing(ind_code) & missing(i_reason) & missing(i_culture) & missing(i_stop)
            }
            keep record_id survey_id survey_date ward sid ind_code i_reason i_culture i_stop
            if `first' {
                save `longind', replace
                local first = 0
            }
            else {
                append using `longind'
                save `longind', replace
            }
        }
        use `longind', clear
        save `ind', replace
    }
    else {
        display as error _newline "WARNING: using only the first indication stored in the Stata patients file."
        display as error "For hospital sign-off, rerun with every survey's WHO Indication CSV."
        generate byte ind_code = indication
        generate byte i_reason = reason_in_notes
        generate byte i_culture = culture_taken
        generate byte i_stop = stop_review_date
        keep record_id survey_id survey_date ward sid ind_code i_reason i_culture i_stop
        save `ind', replace
    }
}

* ------------------------------ Analysis table -------------------------------
use `pat', clear
generate str1 unit = "p"
append using `ind', generate(added_i)
replace unit = "i" if added_i == 1
drop added_i

preserve
    use `abx', clear
    keep if included == 1
    generate str1 unit = "a"
    tempfile included_ab
    save `included_ab'
restore
append using `included_ab'

local K prev access watch reserve parenteral reason stop cult guide spLong combo hai
local EXTRA notrec nc targeted guide_pt guide_all sp_all

foreach k in `K' `EXTRA' {
    generate byte d_`k' = 0
    generate byte n_`k' = 0
    generate byte b_`k' = 0
}

replace d_prev = 1 if unit == "p" & inlist(on_antimicrobial, 0, 1)
replace n_prev = 1 if d_prev & on_antimicrobial == 1
replace b_prev = 1 if unit == "p" & !inlist(on_antimicrobial, 0, 1)

foreach k in access watch reserve notrec nc {
    replace d_`k' = 1 if unit == "a"
}
replace n_access = 1 if unit == "a" & aware == 1
replace n_watch = 1 if unit == "a" & aware == 2
replace n_reserve = 1 if unit == "a" & aware == 3
replace n_notrec = 1 if unit == "a" & aware == 5
replace n_nc = 1 if unit == "a" & !inlist(aware, 1, 2, 3, 5)

replace d_parenteral = 1 if unit == "a" & inlist(route, 1, 2, 3, 4)
replace n_parenteral = 1 if d_parenteral & route == 1
replace b_parenteral = 1 if unit == "a" & !inlist(route, 1, 2, 3, 4)

replace d_reason = 1 if unit == "i" & inlist(i_reason, 0, 1)
replace n_reason = 1 if d_reason & i_reason == 1
replace b_reason = 1 if unit == "i" & !inlist(i_reason, 0, 1)

replace d_stop = 1 if unit == "i" & inlist(i_stop, 0, 1)
replace n_stop = 1 if d_stop & i_stop == 1
replace b_stop = 1 if unit == "i" & !inlist(i_stop, 0, 1)

replace d_cult = 1 if unit == "i" & inlist(ind_code, 1, 2) & inlist(i_culture, 0, 1)
replace n_cult = 1 if d_cult & i_culture == 1
replace b_cult = 1 if unit == "i" & inlist(ind_code, 1, 2) & !inlist(i_culture, 0, 1)

replace d_guide = 1 if unit == "a" & inlist(guideline_compliant, 0, 1)
replace n_guide = 1 if d_guide & guideline_compliant == 1
replace b_guide = 1 if unit == "a" & missing(guideline_compliant) & guideline_compliant != .a

replace d_guide_all = 1 if unit == "a" & (inlist(guideline_compliant, 0, 1) | guideline_compliant == .a)
replace n_guide_all = 1 if d_guide_all & guideline_compliant == 1

replace d_guide_pt = 1 if unit == "p" & ab_count > 0 & (g_no > 0 | (g_blank == 0 & g_yes > 0))
replace n_guide_pt = 1 if d_guide_pt & g_no == 0

* SP3 is the recorded category "more than one day"; no calculation from clock time.
replace d_spLong = 1 if unit == "i" & inlist(ind_code, 3, 4, 5)
replace n_spLong = 1 if d_spLong & ind_code == 5
replace b_spLong = 1 if unit == "i" & ind_code == 9
replace d_sp_all = 1 if unit == "i" & inlist(ind_code, 3, 4, 5, 9)
replace n_sp_all = 1 if d_sp_all & ind_code == 5

replace d_combo = 1 if unit == "p" & on_antimicrobial == 1 & ab_count > 0
replace n_combo = 1 if d_combo & ab_count >= 2
replace b_combo = 1 if unit == "p" & on_antimicrobial == 1 & ab_count == 0

replace d_hai = 1 if unit == "i" & !missing(ind_code) & ind_code != 8
replace n_hai = 1 if d_hai & ind_code == 2
replace b_hai = 1 if unit == "i" & missing(ind_code)

replace d_targeted = 1 if unit == "a" & inlist(treatment_type, 1, 2)
replace n_targeted = 1 if d_targeted & treatment_type == 2

local u_prev p
local u_combo p
local u_guide_pt p
foreach k in access watch reserve notrec nc parenteral guide guide_all targeted {
    local u_`k' a
}
foreach k in reason stop cult spLong sp_all hai {
    local u_`k' i
}

encode ward, generate(wid)
save `units', replace

* ----------------------------- Calculation program ---------------------------
capture program drop pps_calc
program define pps_calc, rclass
    syntax, K(string) SID(integer) [WID(integer -1)] UNIT(string)
    tempfile original

    local cond "sid == `sid'"
    if `wid' != -1 local cond "sid == `sid' & wid == `wid'"

    quietly count if `cond' & d_`k' == 1
    local d = r(N)
    quietly count if `cond' & d_`k' == 1 & n_`k' == 1
    local n = r(N)
    quietly count if `cond' & b_`k' == 1
    local b = r(N)

    local pct = .
    local lo = .
    local hi = .
    local alo = .
    local ahi = .
    local ne = 0
    local gap = 0
    if `d' > 0 {
        if 10 * `d' < 9 * (`d' + `b') local gap = 1
        local p = `n' / `d'
        local z = invnormal(.975)
        local den = 1 + `z'^2 / `d'
        local cen = `p' + `z'^2 / (2 * `d')
        local h = `z' * sqrt(`p' * (1-`p') / `d' + `z'^2 / (4 * `d'^2))
        local lo = 100 * max(0, (`cen' - `h') / `den')
        local hi = 100 * min(1, (`cen' + `h') / `den')
        local pct = 100 * `p'
        local ne = `d'

        if "`unit'" != "p" {
            save `original'
            keep if `cond' & d_`k' == 1
            collapse (sum) n_`k' d_`k', by(record_id)
            local m = _N
            if `m' < `d' {
                if `m' < 2 | `n' == 0 | `n' == `d' {
                    local ne = `m'
                }
                else {
                    generate double resid2 = (n_`k' - `p' * d_`k')^2
                    quietly summarize resid2, meanonly
                    local va = (`m' / (`m' - 1)) * r(sum) / `d'^2
                    if `va' > 0 local ne = min(`d', max(1, `p' * (1-`p') / `va'))
                }
            }
            use `original', clear
        }

        local den = 1 + `z'^2 / `ne'
        local cen = `p' + `z'^2 / (2 * `ne')
        local h = `z' * sqrt(`p' * (1-`p') / `ne' + `z'^2 / (4 * `ne'^2))
        local alo = 100 * max(0, (`cen' - `h') / `den')
        local ahi = 100 * min(1, (`cen' + `h') / `den')
    }
    return scalar num = `n'
    return scalar den = `d'
    return scalar pct = `pct'
    return scalar lo = `lo'
    return scalar hi = `hi'
    return scalar ne = `ne'
    return scalar alo = `alo'
    return scalar ahi = `ahi'
    return scalar blank = `b'
    return scalar gap = `gap'
end

tempname POST WPOST
postfile `POST' int sid str244 survey_id int order str12 indicator ///
    double(num den pct wilson_low wilson_high effective_n adjusted_low adjusted_high unanswered gap) ///
    using `results', replace
postfile `WPOST' int sid str244 survey_id int wid int order str12 indicator ///
    double(num den pct wilson_low wilson_high effective_n adjusted_low adjusted_high unanswered gap) ///
    using `wardresults', replace

local order = 0
foreach k in `K' `EXTRA' {
    local ++order
    forvalues s = 1/`NS' {
        pps_calc, k(`k') sid(`s') unit(`u_`k'')
        post `POST' (`s') ("`sv_`s''") (`order') ("`k'") ///
            (r(num)) (r(den)) (r(pct)) (r(lo)) (r(hi)) (r(ne)) (r(alo)) (r(ahi)) (r(blank)) (r(gap))
    }
}

forvalues s = 1/`NS' {
    quietly levelsof wid if sid == `s' & !missing(wid), local(W_`s')
    foreach w of local W_`s' {
        local order = 0
        foreach k in `K' {
            local ++order
            pps_calc, k(`k') sid(`s') wid(`w') unit(`u_`k'')
            post `WPOST' (`s') ("`sv_`s''") (`w') (`order') ("`k'") ///
                (r(num)) (r(den)) (r(pct)) (r(lo)) (r(hi)) (r(ne)) (r(alo)) (r(ahi)) (r(blank)) (r(gap))
        }
    }
}
postclose `POST'
postclose `WPOST'

* ------------------------------- Ward output ---------------------------------
use `units', clear
keep wid ward
duplicates drop
tempfile wardmap
save `wardmap'

use `wardresults', clear
merge m:1 wid using `wardmap', assert(match) nogenerate
drop wid
order sid survey_id ward order indicator
sort sid ward order
export delimited using "pps_validation_wards.csv", replace

display as text _newline "================ WARD RESULTS: `sv_`target'' ================"
format pct wilson_low wilson_high adjusted_low adjusted_high %8.2f
list ward indicator num den pct adjusted_low adjusted_high if sid == `target' & ///
    inlist(indicator, "prev", "access", "parenteral", "guide"), noobs sepby(ward) abbreviate(14)
display as text "All 12 indicators for every ward and survey: pps_validation_wards.csv"

* ----------------------------- Hospital output -------------------------------
use `results', clear
format pct wilson_low wilson_high adjusted_low adjusted_high %8.2f
format effective_n %9.2f
display as text _newline "================ HOSPITAL RESULTS: `sv_`target'' ================"
display as text "Compare PPS Pro 4.1 with adjusted_low/high (patient-clustered Wilson)."
display as text "wilson_low/high are standard Wilson limits assuming independent observations."
list order indicator num den pct adjusted_low adjusted_high wilson_low wilson_high unanswered ///
    if sid == `target' & order <= 12, noobs abbreviate(14) sep(12)

display as text _newline "Supplementary: notrec, nc, targeted, alternative guideline bases, all surgical prophylaxis"
list indicator num den pct adjusted_low adjusted_high if sid == `target' & order > 12, noobs abbreviate(14)
display as text "gap = 1: fewer than 90% answered; PPS Pro displays a range and suppresses the interval."
export delimited using "pps_validation_results.csv", replace

display as text _newline "Built-in Stata checks: standard Wilson 95% confidence intervals"
forvalues j = 1/12 {
    quietly summarize num if sid == `target' & order == `j', meanonly
    local n = r(mean)
    quietly summarize den if sid == `target' & order == `j', meanonly
    local d = r(mean)
    local k : word `j' of `K'
    if `d' > 0 {
        display as text "`k': `n' / `d'"
        if c(stata_version) >= 17 {
            version 17: cii proportions `d' `n', wilson level(95)
        }
        else {
            cii `d' `n', wilson level(95)
        }
    }
}

* ------------------------------ Multi-round tests ----------------------------
* Pearson chi-square without continuity correction.
* Cochran-Armitage trend scores are actual survey dates in years / 365.25.
* "adj" uses PPS Pro's patient-level effective sample sizes.
tempname TPOST
postfile `TPOST' str12 indicator double(rounds chi_raw chi_raw_p chi_adj chi_adj_p df ///
    z_raw trend_raw_p z_adj trend_adj_p last_diff_pp last_diff_p suppressed) ///
    using `trends', replace

foreach k in `K' {
    local suppressed = 0
    local total_n = 0
    local total_d = 0

    forvalues s = 1/`NS' {
        quietly summarize num if sid == `s' & indicator == "`k'", meanonly
        local rn`s' = r(mean)
        quietly summarize den if sid == `s' & indicator == "`k'", meanonly
        local rd`s' = r(mean)
        quietly summarize effective_n if sid == `s' & indicator == "`k'", meanonly
        local re`s' = r(mean)
        quietly summarize gap if sid == `s' & indicator == "`k'", meanonly
        if r(mean) == 1 | `rd`s'' == 0 local suppressed = 1
        local total_n = `total_n' + `rn`s''
        local total_d = `total_d' + `rd`s''
        local tm`s' = (`date_`s'' - `date_1') / 365.25
    }

    foreach mode in raw adj {
        local X = 0
        local N = 0
        local ST = 0
        local STT = 0
        forvalues s = 1/`NS' {
            local x`s' = `rn`s''
            local y`s' = `rd`s''
            if "`mode'" == "adj" {
                local y`s' = `re`s''
                local x`s' = 0
                if `rd`s'' > 0 local x`s' = `rn`s'' / `rd`s'' * `re`s''
            }
            local X = `X' + `x`s''
            local N = `N' + `y`s''
            local ST = `ST' + `y`s'' * `tm`s''
            local STT = `STT' + `y`s'' * `tm`s'' * `tm`s''
        }

        local chi_`mode' = .
        local cp_`mode' = .
        local z_`mode' = .
        local tp_`mode' = .
        if `NS' >= 2 & `N' > 0 & `X' > 0 & `X' < `N' {
            local p = `X' / `N'
            local chi = 0
            local score = 0
            forvalues s = 1/`NS' {
                local e1 = `y`s'' * `p'
                local e0 = `y`s'' * (1 - `p')
                if `e1' > 0 local chi = `chi' + (`x`s'' - `e1')^2 / `e1'
                if `e0' > 0 local chi = `chi' + (`y`s'' - `x`s'' - `e0')^2 / `e0'
                local score = `score' + `tm`s'' * (`x`s'' - `y`s'' * `p')
            }
            local chi_`mode' = `chi'
            local cp_`mode' = chi2tail(`NS' - 1, `chi')
            local variance = `p' * (1 - `p') * (`STT' - `ST' * `ST' / `N')
            if `variance' > 0 {
                local zz = `score' / sqrt(`variance')
                local z_`mode' = `zz'
                local tp_`mode' = 2 * normal(-abs(`zz'))
            }
        }
    }

    * Last two surveys: pooled two-proportion z test, as in PPS Pro.
    local last_diff = .
    local last_p = .
    if `NS' >= 2 {
        local prevs = `NS' - 1
        if `rd`prevs'' > 0 & `rd`NS'' > 0 {
            local p1 = `rn`prevs'' / `rd`prevs''
            local p2 = `rn`NS'' / `rd`NS''
            local pp = (`rn`prevs'' + `rn`NS'') / (`rd`prevs'' + `rd`NS'')
            local se = sqrt(`pp' * (1-`pp') * (1/`rd`prevs'' + 1/`rd`NS''))
            local last_diff = 100 * (`p2' - `p1')
            if `se' > 0 local last_p = 2 * normal(-abs((`p2' - `p1') / `se'))
            else local last_p = 1
        }
    }

    * Match PPS Pro reporting rules for its displayed tests.
    if `NS' < 3 | `suppressed' {
        local chi_adj = .
        local cp_adj = .
    }
    if `NS' < 3 | `suppressed' | `total_n' < 10 | (`total_d' - `total_n') < 10 {
        local z_adj = .
        local tp_adj = .
    }
    local df = .
    if `NS' >= 2 local df = `NS' - 1

    post `TPOST' ("`k'") (`NS') (`chi_raw') (`cp_raw') (`chi_adj') (`cp_adj') (`df') ///
        (`z_raw') (`tp_raw') (`z_adj') (`tp_adj') (`last_diff') (`last_p') (`suppressed')
}
postclose `TPOST'

use `trends', clear
display as text _newline "================ MULTI-ROUND TESTS ================"
if `NS' < 2 display as text "Only one survey: multi-round tests are not applicable."
if `NS' == 2 display as text "Two surveys: compare the last-difference test. PPS Pro requires three surveys for a trend."
display as text "Compare PPS Pro Charts over time with chi_adj_p and trend_adj_p."
display as text "Raw tests are supplementary and treat every record as independent."
format chi_* z_* last_diff_pp %9.3f
format chi_raw_p chi_adj_p trend_raw_p trend_adj_p last_diff_p %9.6f
list indicator chi_adj chi_adj_p df z_adj trend_adj_p chi_raw_p trend_raw_p last_diff_pp last_diff_p, ///
    noobs abbreviate(12)
export delimited using "pps_validation_trends.csv", replace

* Built-in Pearson test for prevalence across surveys.
use `units', clear
if `NS' >= 2 {
    display as text _newline "Built-in Stata Pearson chi-square: antibiotic prevalence by survey"
    quietly levelsof on_antimicrobial if unit == "p" & inlist(on_antimicrobial, 0, 1), local(prevlevels)
    local nlevels : word count `prevlevels'
    if `nlevels' == 2 {
        tabulate sid on_antimicrobial if unit == "p" & inlist(on_antimicrobial, 0, 1), chi2
    }
}

* --------------------------- Comparison with PPS Pro -------------------------
use `results', clear
keep if order <= 12
keep survey_id indicator num den pct adjusted_low adjusted_high gap
tempfile basecompare
save `basecompare'

preserve
    keep survey_id indicator
    foreach v in pps_n pps_d pps_pct pps_ci_low pps_ci_high {
        generate double `v' = .
    }
    export delimited using "pps_pro_reported_template.csv", replace
restore

capture confirm file "pps_pro_reported.csv"
if !_rc {
    import delimited using "pps_pro_reported.csv", varnames(1) encoding(utf8) case(preserve) clear
    confirm variable survey_id indicator pps_n pps_d pps_pct pps_ci_low pps_ci_high
    isid survey_id indicator
    merge 1:1 survey_id indicator using `basecompare', generate(comparison_link)
    generate double delta_n = pps_n - num
    generate double delta_d = pps_d - den
    generate double delta_pp = pps_pct - pct
    generate double delta_ci_low = pps_ci_low - adjusted_low
    generate double delta_ci_high = pps_ci_high - adjusted_high

    generate str12 status = "PENDING"
    * Both sides undefined: record separately for manual confirmation.
    replace status = "N/A" if comparison_link == 3 & den == 0 & pps_d == 0 & pps_n == 0
    replace status = "FAIL" if comparison_link != 3 & comparison_link != 2
    replace status = "FAIL" if comparison_link == 3 & !missing(pps_n) & pps_n != num
    replace status = "FAIL" if comparison_link == 3 & !missing(pps_d) & pps_d != den
    replace status = "FAIL" if comparison_link == 3 & !missing(delta_pp) & abs(delta_pp) > .1 + 1e-9
    replace status = "FAIL" if comparison_link == 3 & !missing(delta_ci_low) & abs(delta_ci_low) > .2 + 1e-9
    replace status = "FAIL" if comparison_link == 3 & !missing(delta_ci_high) & abs(delta_ci_high) > .2 + 1e-9
    replace status = "PASS" if comparison_link == 3 & den > 0 & gap == 0 & ///
        pps_n == num & pps_d == den & !missing(delta_pp, delta_ci_low, delta_ci_high) & ///
        abs(delta_pp) <= .1 + 1e-9 & abs(delta_ci_low) <= .2 + 1e-9 & abs(delta_ci_high) <= .2 + 1e-9

    display as text _newline "================ PPS PRO VERSUS STATA ================"
    display as text "Delta = PPS Pro minus Stata."
    list survey_id indicator pps_n num pps_d den pps_pct pct delta_pp status, noobs abbreviate(12) sepby(survey_id)
    export delimited using "pps_validation_comparison.csv", replace
}
else {
    display as text _newline "No pps_pro_reported.csv found. A blank comparison template was written to pps_pro_reported_template.csv."
}

use `trends', clear
preserve
    keep indicator
    generate double pps_trend_p = .
    generate double pps_chi_p = .
    export delimited using "pps_pro_reported_trends_template.csv", replace
restore

capture confirm file "pps_pro_reported_trends.csv"
if !_rc {
    import delimited using "pps_pro_reported_trends.csv", varnames(1) encoding(utf8) case(preserve) asdouble clear
    confirm variable indicator pps_trend_p pps_chi_p
    isid indicator
    merge 1:1 indicator using `trends', generate(comparison_link)
    generate str12 trend_status = "PENDING"
    replace trend_status = "FAIL" if !missing(pps_trend_p) & (missing(trend_adj_p) | abs(pps_trend_p-trend_adj_p) > .001 + 1e-9)
    replace trend_status = "PASS" if !missing(pps_trend_p) & !missing(trend_adj_p) & abs(pps_trend_p-trend_adj_p) <= .001 + 1e-9
    generate str12 chi_status = "PENDING"
    replace chi_status = "FAIL" if !missing(pps_chi_p) & (missing(chi_adj_p) | abs(pps_chi_p-chi_adj_p) > .001 + 1e-9)
    replace chi_status = "PASS" if !missing(pps_chi_p) & !missing(chi_adj_p) & abs(pps_chi_p-chi_adj_p) <= .001 + 1e-9
    display as text _newline "PPS Pro versus Stata: multi-round p-values"
    list indicator pps_trend_p trend_adj_p trend_status pps_chi_p chi_adj_p chi_status, noobs abbreviate(14)
    export delimited using "pps_validation_trend_comparison.csv", replace
}

display as text _newline "Finished. Retain pps_validation.log and the pps_validation_*.csv files with the signed validation sheet."
display as text "Share aggregate results only, after hospital approval."
log close ppsval
