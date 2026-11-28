*! version 1.2.0.9000  28nov2026  Jesper N. Wulff and Sirio Lonati
*! bootmakr_fit: one fit for bootmakr (internal helper)
*
* bootmakr runs this program once on the data and then, through the
* bootstrap prefix, on every resample. It is a program of its own because
* the prefix cannot call a subprogram of bootmakr.ado. It is not meant to be
* called by users.
*
* For one data set it leaves behind in e():
*   e(bnd)     1 x nkd  bias-adjusted estimate at each kd (missing if the
*                       bound could not be computed)
*   e(est)     coefficient of the treatment
*   e(se)      its conventional standard error
*   e(dof)     residual degrees of freedom
*   e(scale)   e(se) * sqrt(e(dof)); with e(est) it gives the adjusted
*              estimate for any strength of the omitted variable
*   e(r2d)     partial R2 of the benchmark with the treatment given the
*              other covariates
*   e(r2y)     partial R2 of the benchmark with the outcome given the
*              treatment and the other covariates
*   e(r2s)     e(r2d) measured with the semi-weights (equal to e(r2d)
*              without semi-weights)
* and, with the option strict (bootmakr's own call on the data), e(N_pos),
* e(rank), e(ncap) (the number of kd at which the implied r2yz_dx was set to
* 1), e(fallback) and, where the closed form was used, e(bounds), laid out
* as sensemakr's.
*
* Three ways to the adjusted estimates:
*   smcmd()   the sensemakr command line of bootmakr 1.2.0 is run as it is
*             and the estimates are read from its e(bounds), so unweighted
*             results are those of 1.2.0. Where sensemakr stops with return
*             code 3498 the closed form takes over (see below);
*   wvar()    weighted run: sensemakr does not accept weights, so the bound
*             (Cinelli and Hazlett 2020; with semivar() equations 25 and 26
*             of Wainstein and Hazlett 2026) and the adjusted estimate are
*             computed here in closed form;
*   fixmat()  the bias factor of each kd and the benchmark's partial R2 are
*             taken from a matrix (bootmakr's fixbenchmark option).
*
* Where the implied r2yz_dx exceeds 1. sensemakr for R sets it to 1 with a
* warning and goes on; sensemakr for Stata stops with return code 3498, and
* stops with the same code where a benchmark does not allow the kd at all
* (implied r2dz_x at or above 1). bootmakr follows the R rule, so that the
* two packages agree: when sensemakr stops with 3498, kd(), ky() and the
* table's benchmark are known and the column asked for is the adjusted
* estimate, the closed form is used with r2yz_dx set to 1. No bound, as
* before, where the table's benchmark or any other benchmark in allb() or
* allg() does not allow the kd (sensemakr for R stops there as well).
program define bootmakr_fit, eclass
    version 14.0
    syntax varlist(min=2 fv ts) [if] [in], treat(varname fv ts) nkd(integer) ///
        [BENCHvars(varlist fv ts) kd(numlist >0) ky(numlist >0) ///
         row(integer 1) col(integer 5) smcmd(string asis) ///
         wvar(varname numeric) semivar(varname numeric) wprogram(string asis) ///
         fixmat(name) allb(varlist fv ts) allg(varlist fv ts) strict]

    // Weights re-estimated on the data set in memory (the data, or a
    // resample). A failure here is a failed replication.
    if `"`wprogram'"' != "" {
        if "`strict'" != "" {
            capture noisily `wprogram'
        }
        else {
            capture `wprogram'
        }
        if _rc != 0 {
            display as error "wprogram(): `wprogram' failed"
            exit _rc
        }
    }

    marksample touse
    local wexp ""
    local wsemi ""
    if "`wvar'" != "" {
        quietly count if `touse' & (missing(`wvar') | `wvar' < 0)
        if r(N) > 0 {
            display as error "weights must be non-negative and not missing"
            exit 402
        }
        local wexp "[aweight = `wvar']"
        if "`semivar'" != "" {
            quietly count if `touse' & (missing(`semivar') | `semivar' < 0)
            if r(N) > 0 {
                display as error "semi-weights must be non-negative and not missing"
                exit 402
            }
            local wsemi "[aweight = `semivar']"
        }
    }

    gettoken depvar regs : varlist
    local regs_d : list regs - treat

    tempname est se dof scale r2d r2y r2s bnd bounds npos rank
    scalar `est'   = .
    scalar `se'    = .
    scalar `dof'   = .
    scalar `scale' = .
    scalar `r2d'   = .
    scalar `r2y'   = .
    scalar `r2s'   = .
    scalar `npos'  = .
    scalar `rank'  = .
    matrix `bnd'   = J(1, `nkd', .)

    // ---- Outcome model: coefficient, scale, benchmark with the outcome ----
    capture quietly regress `depvar' `regs' `wexp' if `touse'
    if _rc == 0 {
        scalar `npos' = e(N)
        scalar `rank' = e(rank)
        capture {
            scalar `est' = _b[`treat']
            scalar `se'  = _se[`treat']
            scalar `dof' = e(df_r)
        }
        if _rc != 0 | missing(`est') | missing(`se') | `se' <= 0 | missing(`dof') {
            scalar `est' = .
            scalar `se'  = .
        }
        else {
            scalar `scale' = `se' * sqrt(`dof')
        }
        if "`benchvars'" != "" & "`fixmat'" == "" {
            capture quietly testparm `benchvars'
            if _rc == 0 {
                if r(df) > 0 & r(F) < . {
                    scalar `r2y' = r(df) * r(F) / (r(df) * r(F) + r(df_r))
                }
            }
        }
    }

    // ---- Treatment model: benchmark with the treatment ----
    if "`benchvars'" != "" & "`fixmat'" == "" {
        capture quietly regress `treat' `regs_d' `wexp' if `touse'
        if _rc == 0 {
            capture quietly testparm `benchvars'
            if _rc == 0 {
                if r(df) > 0 & r(F) < . {
                    scalar `r2d' = r(df) * r(F) / (r(df) * r(F) + r(df_r))
                }
            }
        }
        if "`wsemi'" != "" {
            capture quietly regress `treat' `regs_d' `wsemi' if `touse'
            if _rc == 0 {
                capture quietly testparm `benchvars'
                if _rc == 0 {
                    if r(df) > 0 & r(F) < . {
                        scalar `r2s' = r(df) * r(F) / (r(df) * r(F) + r(df_r))
                    }
                }
            }
        }
        else {
            scalar `r2s' = `r2d'
        }
    }

    // ---- Adjusted estimates ----
    tempvar es
    local have_es = 0
    local have_bounds = 0
    local closed = 0
    local fallback = 0
    local ncap = 0
    if "`fixmat'" != "" {
        // strength of the omitted variable held at the original fit's value
        scalar `r2d' = el(`fixmat', 1, `nkd' + 1)
        scalar `r2y' = el(`fixmat', 1, `nkd' + 2)
        scalar `r2s' = el(`fixmat', 1, `nkd' + 3)
        if `est' < . {
            forvalues i = 1/`nkd' {
                matrix `bnd'[1, `i'] = sign(`est') * (abs(`est') - `scale' * el(`fixmat', 1, `i'))
            }
        }
    }
    else if `"`smcmd'"' != "" {
        // bootmakr 1.2.0: sensemakr itself
        capture `smcmd'
        local smrc = _rc
        if `smrc' == 0 {
            forvalues i = 1/`nkd' {
                local r = cond(`nkd' > 1, `i', `row')
                matrix `bnd'[1, `i'] = el(e(bounds), `r', `col')
            }
            quietly generate byte `es' = e(sample)
            local have_es = 1
        }
        else if `smrc' == 3498 & "`kd'" != "" & `col' == 5 & "`benchvars'" != "" {
            // sensemakr stopped at a bound: closed form, r2yz_dx set to 1
            local closed = 1
            local fallback = 1
        }
        else if "`strict'" != "" {
            exit `smrc'
        }
    }
    else {
        // weighted run: closed form
        local closed = 1
    }
    if `closed' {
        local allok = 1
        if `fallback' {
            // a benchmark of the call that does not allow the kd leaves the
            // fit without a bound, whichever benchmark the table reads
            tempname r2j zero
            scalar `zero' = 0
            local nb : word count `allb'
            local nall = `nb' + ("`allg'" != "")
            capture quietly regress `treat' `regs_d' if `touse'
            if _rc != 0 {
                local allok = 0
            }
            else {
                forvalues j = 1/`nall' {
                    if `j' <= `nb' {
                        local bj : word `j' of `allb'
                    }
                    else {
                        local bj "`allg'"
                    }
                    scalar `r2j' = .
                    capture quietly testparm `bj'
                    if _rc == 0 {
                        if r(df) > 0 & r(F) < . {
                            scalar `r2j' = r(df) * r(F) / (r(df) * r(F) + r(df_r))
                        }
                    }
                    foreach k of numlist `kd' {
                        _bmfit_bound, r2d(`r2j') r2y(`zero') r2s(`r2j') kd(`k') ky(`k')
                        if r(code) != 0 {
                            local allok = 0
                        }
                    }
                }
            }
        }
        matrix `bounds' = J(`nkd', 6, .)
        matrix colnames `bounds' = kd ky r2dz_x r2yz_dx adjusted_e adjusted_se
        forvalues i = 1/`nkd' {
            local k  : word `i' of `kd'
            local k2 : word `i' of `ky'
            if "`k2'" == "" local k2 `k'
            _bmfit_bound, r2d(`r2d') r2y(`r2y') r2s(`r2s') kd(`k') ky(`k2')
            if r(code) != 0 | `est' >= . {
                local allok = 0
                if "`strict'" != "" & !`fallback' {
                    if r(code) == 1 {
                        display as error "Impossible value: the implied bound on r2dz_x reaches 1. Try a lower kd."
                    }
                    else {
                        display as error "the benchmark's partial R2 or the treatment coefficient could not be computed"
                    }
                    exit 498
                }
            }
            else {
                local ncap = `ncap' + r(capped)
                matrix `bounds'[`i', 1] = `k'
                matrix `bounds'[`i', 2] = `k2'
                matrix `bounds'[`i', 3] = r(r2dz)
                matrix `bounds'[`i', 4] = r(r2yz)
                matrix `bounds'[`i', 5] = sign(`est') * (abs(`est') - `scale' * r(bf))
                matrix `bounds'[`i', 6] = sqrt((1 - r(r2yz)) / (1 - r(r2dz))) * `se' * sqrt(`dof' / (`dof' - 1))
            }
        }
        // sensemakr stopped and the closed form has no bound either: stop
        // with sensemakr's return code, so that the caller shows its message
        if `fallback' & !`allok' & "`strict'" != "" {
            exit `smrc'
        }
        // as with sensemakr, one kd without a bound leaves the fit without any
        if `allok' {
            forvalues i = 1/`nkd' {
                matrix `bnd'[1, `i'] = el(`bounds', `i', 5)
            }
            local have_bounds = 1
        }
    }

    if !`have_es' {
        quietly generate byte `es' = `touse'
    }
    ereturn post, esample(`es')
    ereturn matrix bnd = `bnd'
    ereturn scalar est   = `est'
    ereturn scalar se    = `se'
    ereturn scalar dof   = `dof'
    ereturn scalar scale = `scale'
    ereturn scalar r2d   = `r2d'
    ereturn scalar r2y   = `r2y'
    ereturn scalar r2s   = `r2s'
    if "`strict'" != "" {
        ereturn scalar N_pos = `npos'
        ereturn scalar rank  = `rank'
        ereturn scalar ncap  = `ncap'
        ereturn scalar fallback = `fallback'
        if `have_bounds' {
            ereturn matrix bounds = `bounds'
        }
    }
end

* Bound on the two partial R2 of the omitted variable for a benchmark with
* partial R2 r2d (treatment, under the weights), r2y (outcome) and r2s
* (treatment, under the semi-weights):
*   r2dz_x  = kd * r2s / (1 - r2d)
*   r2zxj   = kd * r2s / (1 - kd * r2s) * r2d / (1 - r2d)
*   r2yz_dx = ((sqrt(ky) + sqrt(r2zxj)) / sqrt(1 - r2zxj))^2 * r2y / (1 - r2y)
* With r2s = r2d this is the bound of Cinelli and Hazlett (2020). r(code) is
* 0 if the bound exists, 1 if the treatment side reaches 1, 3 if an input is
* missing or outside [0, 1]. Where the outcome side exceeds 1 it is set to 1
* and r(capped) is 1, as in sensemakr for R (sensemakr for Stata stops
* there).
* r2d(), r2y() and r2s() take the names of scalars, so that no digit is lost.
program define _bmfit_bound, rclass
    version 14.0
    syntax , r2d(name) r2y(name) r2s(name) kd(real) ky(real)
    return scalar code = 3
    return scalar capped = 0
    return scalar r2dz = .
    return scalar r2yz = .
    return scalar bf   = .
    if missing(`r2d') | missing(`r2y') | missing(`r2s') exit
    if `r2d' < 0 | `r2d' >= 1 | `r2y' < 0 | `r2y' > 1 | `r2s' < 0 | `r2s' > 1 exit
    tempname dz zx raw
    return scalar code = 1
    if `r2s' > 0 {
        if `kd' >= (1 - `r2d') / `r2s' exit
    }
    scalar `dz' = `kd' * `r2s' / (1 - `r2d')
    scalar `zx' = `kd' * (`r2s' * `r2d') / ((1 - `kd' * `r2s') * (1 - `r2d'))
    if `dz' >= 1 | `zx' >= 1 | `zx' < 0 exit
    scalar `raw' = ((sqrt(`ky') + sqrt(`zx')) / sqrt(1 - `zx'))^2 * (`r2y' / (1 - `r2y'))
    if missing(`raw') | `raw' > 1 {
        scalar `raw' = 1
        return scalar capped = 1
    }
    return scalar code = 0
    return scalar r2dz = `dz'
    return scalar r2yz = `raw'
    return scalar bf   = sqrt(`raw' * `dz' / (1 - `dz'))
end
