*! version 1.2.0.9000  28nov2026  Jesper N. Wulff and Sirio Lonati
*! bootmakr: Bootstrap inference for sensemakr sensitivity analysis
program define bootmakr, rclass
    version 14.0

    // ----------------------------------------------------------------
    // Two-pass parsing
    // Stata's optional [varlist] consumes all variables in memory when
    // no varlist is typed on the command line, making it impossible to
    // distinguish "no varlist" from "all variables". We first do a
    // lightweight parse to detect program() mode, then re-parse with
    // the correct varlist requirement.
    // ----------------------------------------------------------------

    // Save original command line
    local cmdline `"`0'"'

    // First pass: detect program() and grab anything before the comma
    syntax [anything] [if] [in] [fw aw pw iw], ///
        treat(string) [PROGram(string) *]

    local program_mode = ("`program'" != "")

    // Validate mode
    if `program_mode' & `"`anything'"' != "" {
        display as error "program() and varlist are mutually exclusive"
        exit 198
    }
    if !`program_mode' & `"`anything'"' == "" {
        display as error "varlist required, or use program() option"
        exit 100
    }

    // Second pass: full parse with correct varlist handling
    local 0 `"`cmdline'"'

    if `program_mode' {
        // Program mode: no varlist, treat() is a display label
        syntax [if] [in] [fw aw pw iw], ///
            treat(string) ///
            PROGram(string) ///
            [REPs(integer 1000)] ///
            [seed(integer -1)] ///
            [cluster(varlist)] ///
            [idcluster(varname)] ///
            [strata(varname)] ///
            [dots(integer 0)] ///
            [saving(string)] ///
            [boundsindex(numlist min=2 max=2 integer)] ///
            [benchmark(varlist fv ts)] ///
            [gbenchmark(varlist fv ts)] ///
            [kd(numlist >0)] ///
            [ky(numlist >0)] ///
            [kr(numlist >0 <=1)] ///
            [q(real 1)] ///
            [alpha(real 0.05)] ///
            [Level(cilevel)] ///
            [r2dxj_x(numlist >=0 <=1)] ///
            [r2yxj_dx(numlist >=0 <=1)] ///
            [bound_label(string)] ///
            [reduce] ///
            [suppress] ///
            [verbose] ///
            [plot] ///
            [converge(string)]
    }
    else {
        // Standard mode: required varlist with fv/ts expansion
        syntax varlist(min=2 fv ts) [if] [in] [fw aw pw iw], ///
            treat(varname fv ts) ///
            [REPs(integer 1000)] ///
            [seed(integer -1)] ///
            [cluster(varlist)] ///
            [idcluster(varname)] ///
            [strata(varname)] ///
            [dots(integer 0)] ///
            [saving(string)] ///
            [boundsindex(numlist min=2 max=2 integer)] ///
            [benchmark(varlist fv ts)] ///
            [gbenchmark(varlist fv ts)] ///
            [kd(numlist >0)] ///
            [ky(numlist >0)] ///
            [kr(numlist >0 <=1)] ///
            [q(real 1)] ///
            [alpha(real 0.05)] ///
            [Level(cilevel)] ///
            [r2dxj_x(numlist >=0 <=1)] ///
            [r2yxj_dx(numlist >=0 <=1)] ///
            [bound_label(string)] ///
            [reduce] ///
            [suppress] ///
            [verbose] ///
            [plot] ///
            [converge(string)] ///
            [FIXBenchmark] ///
            [CONTour(string)] ///
            [SEMIweights(varlist numeric)] ///
            [WPROGram(string asis)] ///
            [TWOWAYCrit(string)]
    }

    // Warn about sensemakr-specific options that are ignored in program() mode
    if `program_mode' {
        local ignored_opts ""
        if "`benchmark'" != "" local ignored_opts "`ignored_opts' benchmark()"
        if "`gbenchmark'" != "" local ignored_opts "`ignored_opts' gbenchmark()"
        if "`r2dxj_x'" != "" local ignored_opts "`ignored_opts' r2dxj_x()"
        if "`r2yxj_dx'" != "" local ignored_opts "`ignored_opts' r2yxj_dx()"
        if "`bound_label'" != "" local ignored_opts "`ignored_opts' bound_label()"
        if "`reduce'" != "" local ignored_opts "`ignored_opts' reduce"
        if "`suppress'" != "" local ignored_opts "`ignored_opts' suppress"
        if `q' != 1 local ignored_opts "`ignored_opts' q()"
        if "`ignored_opts'" != "" {
            display as text "Note: In program() mode, the following options are passed"
            display as text "      to sensemakr by your program, not by bootmakr:`ignored_opts'"
        }
    }

    // A benchmark is needed in standard mode: without one sensemakr leaves no
    // e(bounds) behind and there is nothing to bootstrap.
    if !`program_mode' & "`benchmark'" == "" & "`gbenchmark'" == "" & ///
        "`r2dxj_x'" == "" & "`r2yxj_dx'" == "" {
        display as error "benchmark() or gbenchmark() required"
        exit 198
    }

    // ------------------------------------------------------------------
    // Options added after 1.2.0 (standard mode only)
    // ------------------------------------------------------------------
    // Weighted runs: sensemakr does not accept weights and the bootstrap
    // prefix does not accept them on the command it runs, so bound and
    // adjusted estimate are computed in closed form by bootmakr_fit, which
    // takes the weight as a variable. Only what that closed form covers is
    // allowed with weights.
    local weighted = 0
    if !`program_mode' & "`weight'" != "" {
        local weighted = 1
        if !inlist("`weight'", "aweight", "pweight") {
            display as error "only aweights and pweights are allowed"
            exit 101
        }
        if "`kr'" != "" | "`r2dxj_x'" != "" | "`r2yxj_dx'" != "" | ///
            "`bound_label'" != "" | "`reduce'" != "" | `q' != 1 {
            display as error "kr(), r2dxj_x(), r2yxj_dx(), bound_label(), reduce and q() are not available with weights"
            exit 198
        }
        if "`benchmark'" != "" & "`gbenchmark'" != "" {
            display as error "with weights specify benchmark() or gbenchmark(), not both"
            exit 198
        }
    }
    if !`weighted' & ("`semiweights'" != "" | `"`wprogram'"' != "") {
        display as error "semiweights() and wprogram() need weights: [aweight = varname] or [pweight = varname]"
        exit 198
    }
    if "`semiweights'" != "" {
        local n_semi : word count `semiweights'
        local n_bsemi : word count `benchmark'
        if "`gbenchmark'" != "" local n_bsemi = 1
        if `n_semi' != `n_bsemi' {
            display as error "semiweights() takes one variable per benchmark() variable (one for gbenchmark()): " ///
                "`n_semi' given, `n_bsemi' needed"
            exit 198
        }
    }
    // In standard mode the benchmark the table refers to is known (it is
    // worked out below, from the rows of e(bounds))
    local tablebench = !`program_mode'

    // ------------------------------------------------------------------
    // Two cluster variables: the two-way cluster bootstrap of the R package
    // (Cameron, Gelbach and Miller 2011). Three bootstrap runs, resampling
    // the clusters of the first variable, of the second, and of their
    // intersection, give three variances of the adjusted estimate, combined
    // as V = V_G + V_H - V_GH. With one cluster variable or none nothing
    // below changes.
    // ------------------------------------------------------------------
    local n_clu : word count `cluster'
    if `n_clu' > 2 {
        display as error "cluster() takes one or two variables"
        exit 198
    }
    local twoway = (`n_clu' == 2)
    local tw_t = 0
    local tw_df = .
    local tw_negfix = 0
    if "`twowaycrit'" != "" {
        if !inlist("`twowaycrit'", "normal", "t") {
            display as error "twowaycrit() must be normal or t"
            exit 198
        }
        if !`twoway' {
            display as text "Note: twowaycrit() applies with two cluster variables only and is ignored."
        }
        else {
            local tw_t = ("`twowaycrit'" == "t")
        }
    }
    if `twoway' {
        if `program_mode' {
            display as error "two cluster variables are not available with program()"
            exit 198
        }
        if "`strata'" != "" {
            display as error "strata() is not supported with two-way clustering"
            exit 198
        }
        if "`idcluster'" != "" {
            display as error "idcluster() is not available with two cluster variables"
            exit 198
        }
        local clu1 : word 1 of `cluster'
        local clu2 : word 2 of `cluster'
        if "`clu1'" == "`clu2'" {
            display as error "cluster(): the two variables must differ"
            exit 198
        }
    }

    // alpha as the user gave it. The line below turns the default 0.05 into
    // 1 - level/100, which is not the same double (0.05000000000000004 for
    // level 95); the robustness value and the breakdown kd compare p-values
    // with alpha and use the clean number.
    local alpha_c = `alpha'
    if `alpha' == 0.05 {
        local alpha_c = (100 - `level') / 100
    }

    // Handle level() / alpha() interaction
    // level(cilevel) uses Stata's built-in validation (1-99.99). It is never
    // empty: when level() is not typed it holds the session default,
    // c(level). So alpha() and level() conflict only if both differ from
    // their defaults.
    if `alpha' != 0.05 & `level' != c(level) {
        display as error "level() and alpha() are mutually exclusive"
        exit 198
    }
    if `alpha' == 0.05 {
        local alpha = 1 - `level'/100
    }

    // Parse converge suboptions if specified
    local do_converge = 0
    local minreps = 500      // defaults
    local stepsize = 500
    local savedata ""
    local threshold = -1     // flag for not specified

    if "`converge'" != "" {
        local do_converge = 1

        // Parse converge suboptions manually
        while "`converge'" != "" {
            gettoken token converge : converge, parse(" ,")

            if "`token'" == "," {
                continue
            }

            // Check for minreps()
            if regexm("`token'", "^minreps\(([0-9]+)\)$") {
                local minreps = regexs(1)
            }
            // Check for stepsize()
            else if regexm("`token'", "^stepsize\(([0-9]+)\)$") {
                local stepsize = regexs(1)
            }
            // Check for threshold()
            else if regexm("`token'", "^threshold\(([0-9]+)\)$") {
                local threshold = regexs(1)
            }
            // Check for savedata()
            else if regexm("`token'", "^savedata\((.+)\)$") {
                local savedata = regexs(1)
            }
            else if "`token'" != "" {
                display as error "converge(): option `token' not recognized"
                exit 198
            }
        }

        // Set default threshold if not specified (75% of reps)
        if `threshold' == -1 {
            local threshold = round(0.75 * `reps')
        }

        // Validate convergence inputs
        if `minreps' >= `reps' {
            display as error "converge(minreps()) must be less than reps()"
            exit 198
        }
        if `stepsize' <= 0 {
            display as error "converge(stepsize()) must be positive"
            exit 198
        }
        if `threshold' > `reps' {
            display as error "converge(threshold()) must be less than or equal to reps()"
            exit 198
        }
        if `threshold' < `minreps' {
            display as error "converge(threshold()) must be greater than or equal to minreps()"
            exit 198
        }
    }

    // Parse contour(): what to draw (ci, estimate or pvalue) and suboptions
    local do_contour = 0
    local ct_value "ci"
    local ct_lim = -1
    local ct_limy = -1
    local ct_grid = 100
    local ct_levels = 10
    local ct_save ""
    if `"`contour'"' != "" {
        local do_contour = 1
        local ctrest `"`contour'"'
        while `"`ctrest'"' != "" {
            gettoken token ctrest : ctrest, parse(" ,")
            if "`token'" == "," {
                continue
            }
            if inlist("`token'", "ci", "estimate", "pvalue") {
                local ct_value "`token'"
            }
            else if regexm("`token'", "^lim\(([0-9.]+)\)$") {
                local ct_lim = regexs(1)
            }
            else if regexm("`token'", "^limy\(([0-9.]+)\)$") {
                local ct_limy = regexs(1)
            }
            else if regexm("`token'", "^grid\(([0-9]+)\)$") {
                local ct_grid = regexs(1)
            }
            else if regexm("`token'", "^levels\(([0-9]+)\)$") {
                local ct_levels = regexs(1)
            }
            else if regexm("`token'", "^savedata\((.+)\)$") {
                local ct_save = regexs(1)
            }
            else if "`token'" != "" {
                display as error "contour(): `token' not recognized"
                exit 198
            }
        }
        if (`ct_lim' != -1 & (`ct_lim' <= 0 | `ct_lim' >= 1)) | ///
            (`ct_limy' != -1 & (`ct_limy' <= 0 | `ct_limy' > 1)) {
            display as error "contour(): lim() must lie between 0 and 1 (exclusive) and limy() between 0 and 1"
            exit 198
        }
        if `ct_grid' < 10 | `ct_levels' < 1 {
            display as error "contour(): grid() must be at least 10 and levels() at least 1"
            exit 198
        }
    }

    // Set default bounds index if not specified
    if "`boundsindex'" == "" {
        local boundsindex "1 5"
    }
    local idx1 : word 1 of `boundsindex'
    local idx2 : word 2 of `boundsindex'

    // Default kd = 1 in standard mode (an omitted variable exactly as strong
    // as the benchmark), matching the R implementation. Without this,
    // sensemakr's own default sweep kd = 1 2 3 runs inside every bootstrap
    // replication and its kd = 3 row can fail ("Implied bound on r2yz_dx
    // greater than 1"), which drops the whole replication although only the
    // kd = 1 row is used. In program() mode kd is the user program's
    // business and is left untouched.
    if !`program_mode' & "`kd'" == "" {
        local kd 1
    }

    // Handle ky defaulting to kd (relevant for standard mode and display)
    if "`ky'" == "" & "`kd'" != "" {
        local ky "`kd'"
    }

    // Count number of kd values (controls number of bootstrap expressions)
    local n_kd = 0
    if "`kd'" != "" {
        foreach val in `kd' {
            local ++n_kd
        }
    }
    else {
        local n_kd = 1
    }

    // Note about convergence with multiple kd
    if `do_converge' & `n_kd' > 1 {
        local kd_first : word 1 of `kd'
        display as text "Note: Convergence diagnostics will use first kd value (`kd_first')"
    }

    // Row of e(bounds) that row i of the table is read from. With a single
    // kd it is the row given in boundsindex(); with several kd the first
    // rows, one per kd, as before. Up to 1.2.0 the row of boundsindex() was
    // read and never used, so that the first row was reported whatever the
    // option said. e(bounds) has one row per benchmark and kd, kd varying
    // within benchmark: the benchmark() variables in the order given, then
    // the gbenchmark() group. So with a single kd the row is the number of
    // the benchmark() variable the table refers to, or, one beyond them,
    // the group; with several kd the table refers to the first benchmark()
    // variable, or to the group if there is none. Up to 1.2.0 the
    // benchmark-strength block described the group whenever gbenchmark()
    // was given, also when benchmark() was given too and the table
    // therefore reported its first variable.
    if `idx1' < 1 | `idx2' < 1 {
        display as error "boundsindex() takes two positive integers"
        exit 198
    }
    forvalues i = 1/`n_kd' {
        local brow`i' = cond(`n_kd' > 1, `i', `idx1')
    }
    local bidx = cond(`n_kd' > 1, 1, `idx1')
    local tb_group = 0
    if !`program_mode' {
        local n_bench : word count `benchmark'
        if `bidx' > `n_bench' {
            if "`gbenchmark'" != "" & `bidx' == `n_bench' + 1 {
                local tb_group = 1
            }
            else {
                display as error "boundsindex(): row `idx1' requested, but with a single kd the bounds have " ///
                    `n_bench' + ("`gbenchmark'" != "") " row(s)"
                exit 198
            }
        }
    }
    if (`weighted' | "`fixbenchmark'" != "") & `idx2' != 5 {
        display as error "with weights or fixbenchmark the column of boundsindex() must be 5 (the adjusted estimate)"
        exit 198
    }
    if `twoway' & `idx2' != 5 {
        display as error "with two cluster variables the column of boundsindex() must be 5 (the adjusted estimate)"
        exit 198
    }

    // Mark sample and weights (standard mode only)
    if !`program_mode' {
        if `weighted' {
            if `"`wprogram'"' != "" {
                // the program refills the weight variable, so the weight
                // must be a variable and not an expression
                local wtry = trim(subinstr(`"`exp'"', "=", "", 1))
                capture confirm numeric variable `wtry'
                if _rc != 0 {
                    display as error "with wprogram() the weight must be a numeric variable, which the program fills"
                    exit 198
                }
                unab wvar : `wtry', max(1)
                capture noisily `wprogram'
                if _rc != 0 {
                    display as error "wprogram(): `wprogram' failed on the data"
                    exit _rc
                }
            }
            else {
                tempvar wvar
                quietly generate double `wvar' `exp'
            }
            marksample touse, zeroweight
            markout `touse' `wvar' `semiweights'
            foreach v in `wvar' `semiweights' {
                quietly count if `touse' & `v' < 0
                if r(N) > 0 {
                    display as error "negative weights encountered"
                    exit 402
                }
            }
            if `"`wprogram'"' != "" & "`semiweights'" == "" & ///
                ("`benchmark'" != "" | "`gbenchmark'" != "") {
                display as text "Warning: the weights are re-estimated by wprogram() and no semiweights() are"
                display as text "         given, so the benchmark is measured with the weights themselves."
                display as text "         Weights built from the covariates balance the benchmark between"
                display as text "         treated and control units; its partial R2 with the treatment is then"
                display as text "         close to zero and the adjusted estimate understates the bias. Supply"
                display as text "         semiweights(), the weights formed without the benchmark. If the"
                display as text "         weights do not depend on the benchmark, give the weight variable in"
                display as text "         semiweights() as well: the results are the same and this warning is"
                display as text "         not shown."
            }
        }
        else {
            marksample touse
        }
    }
    if "`weight'" != "" & `program_mode' {
        local wgt [`weight'`exp']
    }

    // Two-way: one estimation sample for the three runs (a row with a
    // missing value in either cluster variable is out of all of them), the
    // number of clusters in each dimension, and the degrees of freedom of
    // the t reference distribution. All of this comes before the seed is
    // set and draws no random numbers.
    if `twoway' {
        markout `touse' `clu1' `clu2', strok
        _bm_nclust `clu1', touse(`touse')
        local tw_G = r(n)
        _bm_nclust `clu2', touse(`touse')
        local tw_H = r(n)
        _bm_nclust `clu1' `clu2', touse(`touse')
        local tw_GH = r(n)
        if `tw_t' {
            local tw_df = min(`tw_G', `tw_H') - 1
            if `tw_df' < 1 {
                display as error "twowaycrit(t) needs at least two clusters in each dimension"
                exit 198
            }
        }
        // Stata's bootstrap cannot resample a single cluster (it stops with
        // return code 460), so one cluster in a dimension is refused here
        // whatever the reference distribution
        if `tw_G' < 2 | `tw_H' < 2 {
            display as error "two cluster variables: each needs at least two clusters"
            exit 198
        }
        forvalues d = 1/2 {
            local tw_n = cond(`d' == 1, `tw_G', `tw_H')
            if `tw_n' < 10 {
                display as text "Warning: cluster dimension " as result "`clu`d''" as text " has only " ///
                    as result `tw_n' as text " unique value(s). The cluster bootstrap"
                display as text "         on this dimension may give unreliable SEs (rule of thumb: 30+ clusters;"
                display as text "         <10 is clearly small)."
            }
        }
    }

    // (the seed is set immediately before the bootstrap call, below)

    // Build bootstrap expressions for multiple kd values
    local bs_exp ""
    forvalues i = 1/`n_kd' {
        if `i' > 1 {
            local bs_exp "`bs_exp' "
        }
        if `program_mode' {
            local bs_exp "`bs_exp'(bound`i': el(e(bounds), `brow`i'', `idx2'))"
        }
        else {
            local bs_exp "`bs_exp'(bound`i': el(e(bnd), 1, `i'))"
        }
    }

    // Build bootstrap command - construct options carefully
    local bsopts "reps(`reps') level(`=(1-`alpha')*100')"
    if "`cluster'" != "" {
        local bsopts "`bsopts' cl(`cluster')"
    }
    if "`idcluster'" != "" {
        local bsopts "`bsopts' idcluster(`idcluster')"
    }
    if "`strata'" != "" {
        local bsopts "`bsopts' strata(`strata')"
    }
    if `dots' > 0 {
        local bsopts "`bsopts' dots(`dots')"
    }

    // Suppress default bootstrap output unless verbose option specified
    if "`verbose'" == "" {
        local bsopts "`bsopts' notable noheader"
        if `dots' == 0 {
            local bsopts "`bsopts' nodots"
        }
    }

    // Two-way: the options of each of the three runs (cluster and file are
    // added per run)
    local bsopts0 "reps(`reps') level(`=(1-`alpha')*100')"
    if `dots' > 0 {
        local bsopts0 "`bsopts0' dots(`dots')"
    }
    if "`verbose'" == "" {
        local bsopts0 "`bsopts0' notable noheader"
        if `dots' == 0 {
            local bsopts0 "`bsopts0' nodots"
        }
    }

    // The replications are always saved (in a temporary file unless
    // saving() is given). In standard mode they are stored in double
    // precision: besides the adjusted estimates the file holds the
    // coefficient, its scale and the benchmark's partial R2 of every
    // replication, from which the robustness value and the breakdown kd are
    // computed. The table itself is computed from the adjusted estimates
    // rounded to float, which is what bootstrap stored up to 1.2.0, so that
    // its numbers are unchanged.
    if "`saving'" == "" {
        tempfile bsfile
        if `program_mode' {
            local bsopts "`bsopts' saving(`bsfile')"
        }
        else {
            local bsopts "`bsopts' saving(`bsfile', double)"
        }
    }
    else {
        if `program_mode' {
            local bsopts "`bsopts' saving(`saving', replace)"
        }
        else {
            local bsopts "`bsopts' saving(`saving', double replace)"
        }
        local bsfile "`saving'"
    }

    // Build the command to bootstrap
    if `program_mode' {
        // Program mode: user-supplied eclass program
        local smcmd "`program'"
    }
    else {
        // Standard mode: build sensemakr command
        local smcmd "sensemakr `varlist' if `touse' `wgt', treat(`treat')"

        // Add sensemakr options
        if "`benchmark'" != "" {
            local smcmd "`smcmd' benchmark(`benchmark')"
        }
        if "`gbenchmark'" != "" {
            local smcmd "`smcmd' gbenchmark(`gbenchmark')"
        }
        if "`kd'" != "" {
            local smcmd "`smcmd' kd(`kd')"
        }
        if "`ky'" != "" {
            local smcmd "`smcmd' ky(`ky')"
        }
        if "`kr'" != "" {
            local smcmd "`smcmd' kr(`kr')"
        }
        if `q' != 1 {
            local smcmd "`smcmd' q(`q')"
        }
        if `alpha' != 0.05 {
            local smcmd "`smcmd' alpha(`alpha')"
        }
        if "`r2dxj_x'" != "" {
            local smcmd "`smcmd' r2dxj_x(`r2dxj_x')"
        }
        if "`r2yxj_dx'" != "" {
            local smcmd "`smcmd' r2yxj_dx(`r2yxj_dx')"
        }
        if "`bound_label'" != "" {
            local smcmd "`smcmd' bound_label(`bound_label')"
        }
        if "`reduce'" != "" {
            local smcmd "`smcmd' reduce"
        }
        if "`suppress'" != "" {
            local smcmd "`smcmd' suppress"
        }
    }

    // ------------------------------------------------------------------
    // Descriptive benchmark strength (no standard errors involved)
    // ------------------------------------------------------------------
    // (a) implied strength of the omitted variable at each kd/ky, read
    //     from e(bounds) (columns r2dz_x, r2yz_dx) of a full-sample run of
    //     the sensitivity command;
    // (b) observed strength of the benchmark itself: partial R2 with the
    //     treatment given the other covariates (r2dxj_x) and with the
    //     outcome given treatment and covariates (r2yxj_dx), computed as in
    //     sensemakr's benchmarking routine (standard mode only; with several
    //     benchmark() variables, the first one -- the one the adjusted
    //     estimates refer to).
    // (c) the impact of the omitted variable: the product of its partial
    //     correlations with the outcome and with the treatment, both given
    //     the covariates only, i.e. the scale on which the ITCV is stated.
    //     sensemakr's r2yz_dx conditions on the treatment as well, so the
    //     outcome correlation is recovered with the recursion formula for
    //     partial correlations,
    //        r_yz.x = r_yz.dx * sqrt((1 - r_yd.x^2) (1 - r_dz.x^2)) + r_yd.x * r_dz.x,
    //     with r_yd.x the partial correlation of outcome and treatment given
    //     the covariates (sensemakr's e(r2yd_x), signed by e(treat_coef)).
    //     The bounds identify magnitudes only: r_dz.x is taken positive and
    //     r_yz.dx gets the sign of r_yd.x, so that the omitted variable
    //     biases the estimate away from zero (the case sensemakr's
    //     adjustment removes); with the reduce option the sign is reversed.
    // All of these are functions of the data alone and unaffected by the
    // choice of variance estimator. No t-implied correlation or threshold
    // is computed. The full-sample run draws no random numbers, so the
    // bootstrap replications below are unchanged.
    tempname bstr bnds
    tempname o_est o_se o_dof o_scale o_r2d o_r2y o_r2s o_npos sm_rv_q sm_rv_qa
    foreach nm in o_est o_se o_dof o_scale o_r2d o_r2y o_r2s o_npos sm_rv_q sm_rv_qa {
        scalar ``nm'' = .
    }
    local have_bstr = 0
    local have_obs  = 0
    local have_bnds = 0
    local r_yd_x = .
    local impact1 = .
    // The benchmark the table refers to: the group, or the benchmark()
    // variable of the row reported
    local bench_vars ""
    local bench_lab ""
    local semivar ""
    if !`program_mode' {
        local depvar : word 1 of `varlist'
        local regs : list varlist - depvar
        local regs_treat : list regs - treat
        if `tb_group' {
            local bench_vars "`gbenchmark'"
            local bench_lab = subinstr("`gbenchmark'", " ", "+", .)
            if "`semiweights'" != "" local semivar : word 1 of `semiweights'
        }
        else if "`benchmark'" != "" {
            local bench_vars : word `bidx' of `benchmark'
            local bench_lab "`bench_vars'"
            if "`semiweights'" != "" local semivar : word `bidx' of `semiweights'
        }
    }
    // closedfit: the bound of the original fit comes from bootmakr_fit's
    // closed form and not from sensemakr. That is so in a weighted run, and
    // in an unweighted run in which sensemakr stops because the implied
    // R2yz.dx exceeds 1: sensemakr for R sets it to 1 there and goes on, and
    // so does bootmakr (fbopts hands bootmakr_fit what it needs for that).
    local closedfit = 0
    local ncap = 0
    local fbopts ""
    if !`program_mode' & !`weighted' & `idx2' == 5 & "`bench_vars'" != "" {
        local fbkd = cond("`kd'" == "", "1", "`kd'")
        local fbky = cond("`ky'" == "", "`fbkd'", "`ky'")
        local fbopts "kd(`fbkd') ky(`fbky')"
        if "`benchmark'" != "" {
            local fbopts "`fbopts' allb(`benchmark')"
        }
        if "`gbenchmark'" != "" {
            local fbopts "`fbopts' allg(`gbenchmark')"
        }
    }
    if `weighted' {
        // weighted run: bootmakr_fit computes the bound; e(bounds) is laid
        // out as sensemakr's and holds the rows of the table's benchmark
        quietly bootmakr_fit `varlist' if `touse', treat(`treat') nkd(`n_kd') ///
            benchvars(`bench_vars') kd(`kd') ky(`ky') wvar(`wvar') semivar(`semivar') strict
        local closedfit = 1
    }
    else if `program_mode' {
        quietly `smcmd'
    }
    else {
        capture quietly `smcmd'
        local smrc = _rc
        if `smrc' == 3498 & "`fbopts'" != "" {
            capture quietly bootmakr_fit `varlist' if `touse', treat(`treat') nkd(`n_kd') ///
                row(`idx1') col(`idx2') benchvars(`bench_vars') smcmd(`smcmd') `fbopts' strict
            if _rc == 0 {
                if e(fallback) == 1 {
                    local closedfit = 1
                }
            }
        }
        if `smrc' != 0 & !`closedfit' {
            // stop as 1.2.0 did, with sensemakr's own message
            quietly `smcmd'
        }
    }
    if `closedfit' {
        matrix `bnds' = e(bounds)
        local have_bnds = 1
        local ncap = e(ncap)
        foreach nm in est se dof scale r2d r2y r2s {
            scalar `o_`nm'' = e(`nm')
        }
        scalar `o_npos' = e(N_pos)
        local r_yd_x = sign(`o_est') * sqrt((`o_est' / `o_se')^2 / ((`o_est' / `o_se')^2 + `o_dof'))
        // robustness values of Cinelli and Hazlett (2020), as sensemakr
        // computes them, from the t statistic of the fit
        tempname fq fcrit fqa
        scalar `fq' = `q' * abs(`o_est' / `o_se') / sqrt(`o_dof')
        scalar `sm_rv_q' = 0.5 * (sqrt(`fq'^4 + 4 * `fq'^2) - `fq'^2)
        scalar `fcrit' = invttail(`o_dof' - 1, `alpha_c' / 2) / sqrt(`o_dof' - 1)
        scalar `fqa' = `fq' - `fcrit'
        scalar `sm_rv_qa' = cond(`fqa' > 0, 0.5 * (sqrt(`fqa'^4 + 4 * `fqa'^2) - `fqa'^2), 0)
        if `fqa' > 0 & `fq' > 1 / `fcrit' {
            scalar `sm_rv_qa' = (`fq'^2 - `fcrit'^2) / (1 + `fq'^2)
        }
        if `ncap' > 0 {
            display as text "Note: at " as result `ncap' as text " of the " as result `n_kd' ///
                as text " kd the implied R2yz.dx exceeds 1 and is set to 1, as sensemakr"
            display as text "      for R does (sensemakr for Stata stops there). Try a lower kd and/or ky."
        }
    }
    else {
        capture local r_yd_x = sign(e(treat_coef)) * sqrt(e(r2yd_x))
        if _rc != 0 local r_yd_x = .
        capture scalar `sm_rv_q' = e(rv_q)
        capture scalar `sm_rv_qa' = e(rv_qa)
        capture confirm matrix e(bounds)
        if _rc == 0 {
            matrix `bnds' = e(bounds)
            local have_bnds = 1
        }
    }
    if "`reduce'" != "" {
        local sgn = -sign(`r_yd_x')
    }
    else {
        local sgn = sign(`r_yd_x')
    }
    // rows of `bnds' behind the rows of the table
    local maxrow = 0
    forvalues i = 1/`n_kd' {
        local srow`i' = cond(`closedfit', `i', `brow`i'')
        local maxrow = max(`maxrow', `srow`i'')
    }
    if `have_bnds' {
        local bcols : colnames `bnds'
        local c_kd : list posof "kd" in bcols
        local c_ky : list posof "ky" in bcols
        local c_dz : list posof "r2dz_x" in bcols
        local c_yz : list posof "r2yz_dx" in bcols
        if `c_dz' > 0 & `c_yz' > 0 & rowsof(`bnds') >= `maxrow' {
            matrix `bstr' = J(`n_kd', 8, .)
            forvalues i = 1/`n_kd' {
                if `c_kd' > 0 matrix `bstr'[`i', 1] = el(`bnds', `srow`i'', `c_kd')
                if `c_ky' > 0 matrix `bstr'[`i', 2] = el(`bnds', `srow`i'', `c_ky')
                local r2dz = el(`bnds', `srow`i'', `c_dz')
                local r2yz = el(`bnds', `srow`i'', `c_yz')
                matrix `bstr'[`i', 3] = `r2dz'
                matrix `bstr'[`i', 4] = `r2yz'
                matrix `bstr'[`i', 5] = sqrt(`r2dz')
                matrix `bstr'[`i', 6] = sqrt(`r2yz')
                local r_yz_x = `sgn' * sqrt(`r2yz') * sqrt((1 - `r_yd_x'^2) * (1 - `r2dz')) ///
                    + `r_yd_x' * sqrt(`r2dz')
                matrix `bstr'[`i', 7] = `r_yz_x'
                matrix `bstr'[`i', 8] = `r_yz_x' * sqrt(`r2dz')
            }
            matrix colnames `bstr' = kd ky r2dz_x r2yz_dx r_dz_x r_yz_dx r_yz_x impact
            local impact1 = el(`bstr', 1, 8)
            local have_bstr = 1
        }
    }
    local r2dxj_s = .
    if `weighted' {
        if "`bench_vars'" != "" & `o_r2d' < . & `o_r2y' < . {
            local r2dxj_x  = `o_r2d'
            local r2yxj_dx = `o_r2y'
            if "`semivar'" != "" local r2dxj_s = `o_r2s'
            local have_obs = 1
        }
    }
    else if !`program_mode' {
        if "`bench_vars'" != "" {
            capture {
                quietly regress `depvar' `regs' if `touse'
                local rss_full = e(rss)
                local regs_omit : list regs - bench_vars
                quietly regress `depvar' `regs_omit' if `touse'
                local r2yxj_dx = (e(rss) - `rss_full') / e(rss)
                quietly regress `treat' `regs_treat' if `touse'
                local rss_full = e(rss)
                local regs_omit : list regs_treat - bench_vars
                quietly regress `treat' `regs_omit' if `touse'
                local r2dxj_x = (e(rss) - `rss_full') / e(rss)
            }
            if _rc == 0 local have_obs = 1
        }
    }

    // ------------------------------------------------------------------
    // Original fit as bootmakr_fit sees it (standard mode): coefficient,
    // scale and the partial R2 of the table's benchmark. Draws no random
    // numbers and leaves the data as they are.
    // ------------------------------------------------------------------
    local have_base = 0
    local have_bench = 0
    local fitopts ""
    local bs_extra ""
    if !`program_mode' {
        local fitopts "treat(`treat') nkd(`n_kd') row(`idx1') col(`idx2')"
        if `tablebench' {
            local fitopts "`fitopts' benchvars(`bench_vars')"
        }
        if !`weighted' {
            capture quietly bootmakr_fit `varlist' if `touse', `fitopts' smcmd(`smcmd') `fbopts' strict
            if _rc == 0 {
                foreach nm in est se dof scale r2d r2y r2s {
                    scalar `o_`nm'' = e(`nm')
                }
                scalar `o_npos' = e(N_pos)
            }
        }
        local have_base = (`o_est' < . & `o_scale' < .)
        // sensemakr for Stata leaves e(rv_qa) missing when the estimate is
        // not significant at alpha to begin with; the value is then zero
        if `have_base' & `sm_rv_qa' >= . & `sm_rv_q' < . & `o_dof' > 1 {
            if `q' * abs(`o_est' / `o_se') / sqrt(`o_dof') - ///
                invttail(`o_dof' - 1, `alpha_c' / 2) / sqrt(`o_dof' - 1) <= 0 {
                scalar `sm_rv_qa' = 0
            }
        }
        local have_bench = (`have_base' & `tablebench' & `o_r2d' < . & `o_r2y' < . & `o_r2s' < .)

        if "`fixbenchmark'" != "" {
            // bias factor of each kd and the benchmark's partial R2 in the
            // original fit, used unchanged in every replication
            if !`have_bstr' | !`have_bench' {
                display as error "fixbenchmark: the benchmark's strength in the original fit could not be computed"
                exit 498
            }
            tempname fixm
            matrix `fixm' = J(1, `n_kd' + 3, .)
            forvalues i = 1/`n_kd' {
                matrix `fixm'[1, `i'] = sqrt(el(`bstr', `i', 4) * el(`bstr', `i', 3) / (1 - el(`bstr', `i', 3)))
            }
            matrix `fixm'[1, `n_kd' + 1] = `o_r2d'
            matrix `fixm'[1, `n_kd' + 2] = `o_r2y'
            matrix `fixm'[1, `n_kd' + 3] = `o_r2s'
            local fitopts "`fitopts' fixmat(`fixm')"
        }
        else if `weighted' {
            local fitopts "`fitopts' kd(`kd') ky(`ky')"
        }
        else {
            local fitopts `"`fitopts' smcmd(`smcmd') `fbopts'"'
        }
        if `weighted' {
            local fitopts `"`fitopts' wvar(`wvar')"'
            if "`semivar'" != "" & "`fixbenchmark'" == "" {
                local fitopts `"`fitopts' semivar(`semivar')"'
            }
            if `"`wprogram'"' != "" {
                local fitopts `"`fitopts' wprogram(`wprogram')"'
            }
        }
        if `have_base' {
            local bs_extra "(est: e(est)) (scale: e(scale))"
            if `have_bench' {
                local bs_extra "`bs_extra' (r2dxj_x: e(r2d)) (r2yxj_dx: e(r2y))"
                if "`semivar'" != "" {
                    local bs_extra "`bs_extra' (r2dxj_x_semi: e(r2s))"
                }
            }
        }
    }

    // Set seed if provided (immediately before the bootstrap)
    if `seed' > 0 {
        set seed `seed'
    }

    // Run bootstrap
    if `program_mode' {
        bootstrap `bs_exp' `wgt', `bsopts': `smcmd'
    }
    else if `twoway' {
        // Three runs, one after the other, from the one seed set above:
        // clusters of the first variable, of the second, of the
        // intersection. Nothing between them draws random numbers.
        forvalues d = 1/3 {
            if `d' == 1 {
                local tw_cl "`clu1'"
                local tw_lab "cluster: `clu1'"
            }
            else if `d' == 2 {
                local tw_cl "`clu2'"
                local tw_lab "cluster: `clu2'"
            }
            else {
                local tw_cl "`clu1' `clu2'"
                local tw_lab "intersection (`clu1' x `clu2')"
            }
            tempfile twf`d'
            if "`verbose'" != "" | `dots' > 0 {
                display as text "[`d'/3] `tw_lab'"
            }
            bootstrap `bs_exp' `bs_extra', `bsopts0' cl(`tw_cl') saving(`twf`d'', double): ///
                bootmakr_fit `varlist' if `touse', `fitopts'
            if `d' == 1 {
                matrix b_orig = e(b)
                local N = e(N)
            }
            local N_clust`d' = e(N_clust)
        }
    }
    else {
        bootstrap `bs_exp' `bs_extra', `bsopts': bootmakr_fit `varlist' if `touse', `fitopts'
    }

    // Store bootstrap results
    if !`twoway' {
        matrix b_orig = e(b)  // Original point estimate
        local N = e(N)
        local N_clust = e(N_clust)  // Number of clusters
    }
    if `twoway' {
        // The three sets of replications in one file, in double precision:
        // bm_dim says which run a row comes from, bm_rep is its number
        // within the run. Failed replications are summed over the runs; the
        // number of replications reported is that of the run with fewest.
        if `weighted' {
            local N = `o_npos'
        }
        local allok "1"
        forvalues i = 1/`n_kd' {
            local allok "`allok' & !missing(bound`i'_bs_1)"
        }
        local N_misreps = 0
        local N_reps = .
        preserve
        tempfile bsproc twstack
        forvalues d = 1/3 {
            quietly use `twf`d'', clear
            quietly generate byte bm_dim = `d'
            quietly generate long bm_rep = _n
            quietly count if `allok'
            local N_misreps = `N_misreps' + _N - r(N)
            local N_reps = min(`N_reps', r(N))
            if `d' > 1 {
                quietly append using `twstack'
            }
            quietly save `twstack', replace
        }
        sort bm_dim bm_rep
        label variable bm_dim "bootstrap run: 1 `clu1', 2 `clu2', 3 intersection"
        label variable bm_rep "replication within the run"
        quietly save `bsproc'
        if "`saving'" != "" {
            quietly save "`saving'", replace
        }
        restore
        local N_successful = `N_reps'
    }
    else if `program_mode' {
        matrix ci_percentile = e(ci_percentile)
        local N_reps = e(N_reps)
        local N_misreps = e(N_misreps)
        local bsproc "`bsfile'"
    }
    else {
        // The table rests on the adjusted estimates as bootstrap stored them
        // up to 1.2.0, in float. bstat is the program bootstrap itself uses
        // for the percentile interval, so the interval is computed as before.
        if `weighted' {
            local N = `o_npos'
        }
        preserve
        quietly use `bsfile', clear
        local bvars ""
        local allok "1"
        forvalues i = 1/`n_kd' {
            quietly replace bound`i'_bs_1 = float(bound`i'_bs_1)
            local bvars "`bvars' bound`i'_bs_1"
            local allok "`allok' & !missing(bound`i'_bs_1)"
        }
        quietly count if `allok'
        local N_reps = r(N)
        local N_misreps = _N - r(N)
        quietly bstat `bvars', level(`=(1-`alpha')*100')
        matrix ci_percentile = e(ci_percentile)
        tempfile bsproc
        quietly save `bsproc'
        restore
    }

    // Two-way: standard error, interval and p-value of each kd from the
    // three variances (bm_tw_table, below)
    tempname twm
    if `twoway' {
        preserve
        quietly use `bsproc', clear
        mata: bm_tw_table(`n_kd', "b_orig", `alpha_c', `tw_df', "`twm'")
        restore
        matrix colnames `twm' = se ci_lower ci_upper pvalue var_G var_H var_GH var_neg_fix N_G N_H N_GH
        matrix ci_twoway = J(2, `n_kd', .)
        matrix rownames ci_twoway = ll ul
        forvalues i = 1/`n_kd' {
            local obs_coef`i' = b_orig[1, `i']
            local se_boot`i'  = el(`twm', `i', 1)
            local ci_lower`i' = el(`twm', `i', 2)
            local ci_upper`i' = el(`twm', `i', 3)
            local pvalue`i'   = el(`twm', `i', 4)
            local N_ok`i' = min(el(`twm', `i', 9), el(`twm', `i', 10), el(`twm', `i', 11))
            matrix ci_twoway[1, `i'] = `ci_lower`i''
            matrix ci_twoway[2, `i'] = `ci_upper`i''
            if el(`twm', `i', 8) == 1 {
                local tw_negfix = 1
                local tw_k : word `i' of `kd'
                display as text "Warning: two-way variance estimate negative for kd = `tw_k' (V_G + V_H - V_GH = " ///
                    as result %9.0g el(`twm', `i', 5) + el(`twm', `i', 6) - el(`twm', `i', 7) as text ")."
                display as text "         Falling back to max(V_G, V_H) (conservative)."
            }
        }
    }

    // Compute p-values and SE from bootstrap samples for each kd
    if !`twoway' {
    preserve
    quietly use `bsproc', clear

    // Replications in which every bound was computed (the count that R's
    // bootmakr reports as N_successful)
    local allok "1"
    forvalues i = 1/`n_kd' {
        local allok "`allok' & !missing(bound`i'_bs_1)"
    }
    quietly count if `allok'
    local N_successful = r(N)

    // Store results for each kd value
    forvalues i = 1/`n_kd' {
        quietly {
            // Use correct variable name (bound1, bound2, etc.)
            keep if !missing(bound`i'_bs_1)

            // Standard error, and this kd's own number of successful
            // replications (a bound can be missing for one kd and not
            // for another)
            summarize bound`i'_bs_1
            local se_boot`i' = r(sd)
            local mean_boot`i' = r(mean)
            local N_ok`i' = r(N)

            // P-value (two-sided), with this kd's count as denominator
            count if bound`i'_bs_1 <= 0
            local pL = r(N) / `N_ok`i''
            count if bound`i'_bs_1 >= 0
            local pR = r(N) / `N_ok`i''
            local pvalue`i' = 2 * min(`pL', `pR')
        }
        restore, preserve
        quietly use `bsproc', clear
    }
    restore

    // Extract CI bounds for each kd
    forvalues i = 1/`n_kd' {
        local ci_lower`i' = ci_percentile[1, `i']
        local ci_upper`i' = ci_percentile[2, `i']
        local obs_coef`i' = b_orig[1, `i']
    }
    }

    // ------------------------------------------------------------------
    // Robustness value, breakdown kd, standard errors side by side and the
    // robust-to-conventional ratio (standard mode). Computed from the
    // replications already drawn and from the original data; nothing here
    // draws random numbers.
    // ------------------------------------------------------------------
    local do_new = (!`program_mode' & `idx2' == 5 & "`reduce'" == "" & `have_base' & `have_bstr')
    local do_bd = 0
    local have_sec = 0
    local pool_n = 0
    local rv_note ""
    tempname nout sefix bfv secmp serat se_c se_r kfac om om_wo om_cap shr
    if `do_new' {
        // bias factor of each row of the table in the original fit
        matrix `bfv' = J(`n_kd', 1, .)
        forvalues i = 1/`n_kd' {
            if el(`bstr', `i', 3) < 1 {
                matrix `bfv'[`i', 1] = sqrt(el(`bstr', `i', 4) * el(`bstr', `i', 3) / (1 - el(`bstr', `i', 3)))
            }
        }
        local do_bd = `have_bench'
        local hassemi = ("`semivar'" != "")
        preserve
        quietly use `bsproc', clear
        if `twoway' {
            mata: bm_compute2("`o_est' `o_scale' `o_dof' `o_r2d' `o_r2y' `o_r2s'", `alpha_c', `do_bd', `hassemi', "`bfv'", "`nout'", "`sefix'", `tw_df')
        }
        else {
            mata: bm_compute("`o_est' `o_scale' `o_dof' `o_r2d' `o_r2y' `o_r2s'", `alpha_c', `do_bd', `hassemi', "`bfv'", "`nout'", "`sefix'")
        }
        restore
        if `q' != 1 {
            matrix `nout'[1, 1] = .
            local rv_note "The bootstrap robustness value is available for q = 1 only."
        }
        else if el(`nout', 1, 1) >= . {
            local rv_note "The bootstrap robustness value could not be computed."
        }

        // ---- Standard errors of the treatment coefficient: conventional,
        //      and HC1 or CR1 (Stata's own corrections: n/(n-k), and
        //      G/(G-1) * (n-1)/(n-k) with clusters)
        local wconv ""
        local wrob ""
        if `weighted' {
            local wconv "[aweight = `wvar']"
            local wrob  "[pweight = `wvar']"
        }
        if `twoway' {
            // two-way CR1 by inclusion and exclusion: the CR1 variances of
            // the two cluster variables minus that of their intersection;
            // missing if the result is not positive (as in the R package)
            local rob_type "two-way CR1 by `clu1' and `clu2'"
            tempvar twg
            _bm_group `clu1' `clu2', touse(`touse') generate(`twg')
        }
        else if "`cluster'" != "" {
            local vceopt "vce(cluster `cluster')"
            local rob_type "CR1 by `cluster'"
        }
        else {
            local vceopt "vce(robust)"
            local rob_type "HC1"
        }
        scalar `se_c' = .
        scalar `se_r' = .
        capture {
            quietly regress `depvar' `regs' `wconv' if `touse'
            scalar `se_c' = _se[`treat']
            local s_n = e(N)
            local s_k = e(rank)
            local s_df = e(df_r)
            if `twoway' {
                _bm_cr2, cmd(`depvar' `regs' `wrob' if `touse') treat(`treat') c1(`clu1') c2(`clu2') c12(`twg')
                scalar `se_r' = r(se)
            }
            else {
                quietly regress `depvar' `regs' `wrob' if `touse', `vceopt'
                scalar `se_r' = _se[`treat']
            }
        }
        // the ratio of robust to conventional needs the robust standard
        // error; with two cluster variables the table of standard errors is
        // shown also when the two-way closed form is not positive
        local have_rat = 0
        if _rc == 0 & `se_c' > 0 & `se_c' < . & (`se_r' < . | `twoway') {
            local have_sec = 1
            local have_rat = (`se_r' < .)
            // one more regressor in the finite-sample correction: the
            // omitted variable, thought of as included
            scalar `kfac' = .
            if `s_n' - `s_k' - 1 > 0 {
                scalar `kfac' = sqrt((`s_n' - `s_k') / (`s_n' - `s_k' - 1))
            }
            matrix `secmp' = J(`n_kd', 5, .)
            matrix colnames `secmp' = kd bootstrap bootstrap_fixed conventional robust
            forvalues i = 1/`n_kd' {
                matrix `secmp'[`i', 1] = el(`bstr', `i', 1)
                matrix `secmp'[`i', 2] = `se_boot`i''
                matrix `secmp'[`i', 3] = el(`sefix', `i', 1)
                if el(`bstr', `i', 3) < 1 & el(`bstr', `i', 4) <= 1 {
                    scalar `shr' = sqrt((1 - el(`bstr', `i', 4)) / (1 - el(`bstr', `i', 3)))
                    matrix `secmp'[`i', 4] = `shr' * `se_c' * sqrt(`s_df' / (`s_df' - 1))
                    matrix `secmp'[`i', 5] = `shr' * `se_r' * `kfac'
                }
            }

            // ---- Ratio of robust to conventional SE, and its change when
            //      each benchmark is taken out and restored
            scalar `om' = `se_r' / `se_c'
            scalar `om_cap' = `om'
            foreach b of local benchmark {
                local ++pool_n
                local pool`pool_n' "`b'"
                local pool`pool_n'_lab "`b'"
            }
            if "`gbenchmark'" != "" {
                local ++pool_n
                local pool`pool_n' "`gbenchmark'"
                local pool`pool_n'_lab = subinstr("`gbenchmark'", " ", " + ", .)
            }
            if `pool_n' > 0 {
                matrix `serat' = J(`pool_n', 2, .)
                matrix colnames `serat' = omega_without change
                forvalues j = 1/`pool_n' {
                    local regs_wo : list regs - pool`j'
                    local same : list regs_wo == regs
                    if !`same' {
                        scalar `om_wo' = .
                        capture {
                            quietly regress `depvar' `regs_wo' `wconv' if `touse'
                            scalar `om_wo' = _se[`treat']
                            if `twoway' {
                                _bm_cr2, cmd(`depvar' `regs_wo' `wrob' if `touse') treat(`treat') c1(`clu1') c2(`clu2') c12(`twg')
                                scalar `om_wo' = r(se) / `om_wo'
                            }
                            else {
                                quietly regress `depvar' `regs_wo' `wrob' if `touse', `vceopt'
                                scalar `om_wo' = _se[`treat'] / `om_wo'
                            }
                        }
                        if _rc == 0 & `om_wo' < . {
                            matrix `serat'[`j', 1] = `om_wo'
                            matrix `serat'[`j', 2] = `om' - `om_wo'
                            if `om' + (`om' - `om_wo') > `om_cap' {
                                scalar `om_cap' = `om' + (`om' - `om_wo')
                            }
                        }
                    }
                }
            }
        }
    }

    // Get kd values for display
    local kd_list "`kd'"
    if "`kd_list'" == "" {
        local kd_list "."
    }

    // Compute label column width based on longest row label
    local maxlablen = strlen("`treat'")
    if `n_kd' > 1 {
        foreach kd_val in `kd_list' {
            local lablen = strlen("`treat'_`kd_val'")
            if `lablen' > `maxlablen' {
                local maxlablen = `lablen'
            }
        }
    }
    // Minimum width of 13 (matches Stata convention), plus 1 for padding
    local labwidth = max(13, `maxlablen' + 1)
    // Column positions relative to label width
    local c_pipe  = `labwidth' + 1
    local c_coef  = `labwidth' + 5
    local c_se    = `labwidth' + 19
    local c_pval  = `labwidth' + 32
    local c_cil   = `labwidth' + 43
    local c_ciu   = `labwidth' + 55
    local rhs_width = 64
    local total_width = `labwidth' + `rhs_width'

    // Display results in bootstrap-style format
    display _newline as text "Bootstrap results" _col(`=`total_width'-28') "Number of obs" _col(`=`total_width'-10') "=" _col(`=`total_width'-8') as result %9.0fc `N'
    display as text _col(`=`total_width'-28') "Replications" _col(`=`total_width'-10') "=" _col(`=`total_width'-8') as result %9.0fc `N_reps'

    // Add cluster information if clustered with line break
    if `twoway' {
        display ""
        display as text _col(`=`c_pipe'+4') "(Two-way clusters: G = " as result "`clu1'" as text " (" as result `N_clust1' ///
            as text "), H = " as result "`clu2'" as text " (" as result `N_clust2' as text "),"
        display as text _col(`=`c_pipe'+4') " intersection GH (" as result `N_clust3' as text "); " ///
            as result `reps' as text " replications in each of three runs)"
    }
    else if "`cluster'" != "" {
        display ""
        display as text _col(`=`c_pipe'+4') "(Replications based on " as result `N_clust' as text " clusters in " as result "`cluster'" as text ")"
    }

    // Add program mode note
    if `program_mode' {
        display as text _col(`=`c_pipe'+4') "(Using user-supplied program: " as result "`program'" as text ")"
    }

    display as text "{hline `labwidth'}{c TT}{hline `rhs_width'}"
    local ci_head "Percentile"
    if `twoway' {
        local ci_head = cond(`tw_t', "t-approx", "Normal-approx")
    }
    display as text _col(`c_pipe') "{c |}" _col(`=`c_coef'+3') "Observed" _col(`=`c_se'+1') "Bootstrap" _col(`=`c_cil'+6') "`ci_head'"
    display as text _col(`c_pipe') "{c |}" _col(`=`c_coef'+4') "Coef." _col(`=`c_se'+1') "Std. Err." _col(`=`c_pval'+1') "P-value" ///
        _col(`=`c_cil'+1') "[" as text %2.0f `=(1-`alpha')*100' "% Conf. Interval]"
    display as text "{hline `labwidth'}{c +}{hline `rhs_width'}"

    // Display results for each kd value
    local kd_counter = 1
    foreach kd_val in `kd_list' {
        // Create row label
        if `n_kd' > 1 {
            local rowlabel "`treat'_`kd_val'"
        }
        else {
            local rowlabel "`treat'"
        }

        display as text "`rowlabel'" _col(`c_pipe') "{c |}" ///
            _col(`c_coef') as result %9.0g `obs_coef`kd_counter'' ///
            _col(`c_se') as result %9.0g `se_boot`kd_counter'' ///
            _col(`=`c_pval'+1') as result %7.4f `pvalue`kd_counter'' ///
            _col(`=`c_cil'+1') as result %9.0g `ci_lower`kd_counter'' ///
            _col(`=`c_ciu'+1') as result %9.0g `ci_upper`kd_counter''

        local ++kd_counter
    }

    display as text "{hline `labwidth'}{c BT}{hline `rhs_width'}"

    // Note about method
    if `twoway' {
        display as text "Note: two-way cluster bootstrap; SE = sqrt(V_G + V_H - V_GH), H0: " as result "`treat'" as text " = 0"
        if `tw_t' {
            display as text "      CI = est +/- t*SE and p-value from a t distribution with"
            display as text "      min(G, H) - 1 = " as result `tw_df' as text " degrees of freedom"
        }
        else {
            display as text "      CI = est +/- z*SE, p = 2*(1 - Phi(|z|))"
        }
        if `tw_negfix' {
            display as text "      V_G + V_H - V_GH was negative for one or more rows; replaced with"
            display as text "      max(V_G, V_H) (conservative)."
        }
    }
    else {
    display as text "Note: CI is percentile bootstrap confidence interval"
    display as text "      P-value is bootstrap p-value (H0: " as result "`treat'" as text " = 0)"
    }

    // Add note about benchmark, kd and ky levels (standard mode only)
    if !`program_mode' {
        // Determine which benchmark was used
        local bench_used ""
        if "`gbenchmark'" != "" {
            local bench_used "`gbenchmark'"
        }
        else if "`benchmark'" != "" {
            local bench_used "`benchmark'"
        }

        if "`bench_used'" != "" | "`kd'" != "" | "`ky'" != "" {
            local bench_display = cond("`bench_used'" != "", "`bench_used'", "none")
            local kd_display = cond("`kd'" != "", "`kd'", ".")
            local ky_display = cond("`ky'" != "", "`ky'", ".")
            display as text "      Benchmark: " as result "`bench_display'" ///
                as text ", kd = " as result "`kd_display'" as text ", ky = " as result "`ky_display'"
        }
        if "`bench_lab'" != "" & `n_bench' + ("`gbenchmark'" != "") > 1 {
            display as text "      The table refers to benchmark " as result "`bench_lab'"
        }
        if "`fixbenchmark'" != "" {
            display as text "      Benchmark strength held at its value in the original data (fixbenchmark)"
        }
        if `weighted' {
            if `"`wprogram'"' != "" {
                display as text "      Weighted; weights re-estimated in every replication by " as result `"`wprogram'"'
            }
            else {
                display as text "      Weighted; each unit is resampled with its weight"
            }
            if "`semivar'" != "" {
                display as text "      Benchmark measured with semi-weights (Wainstein and Hazlett 2026)"
            }
        }
    }

    // Additional info if there were failed replications
    if `N_misreps' > 0 & `twoway' {
        display as text "Warning: " as result `N_misreps' as text " of " as result 3 * `reps' ///
            as text " replications failed and were dropped (summed across the"
        display as text "         three runs)"
    }
    else if `N_misreps' > 0 {
        display as text "Warning: " as result `N_misreps' as text " replications failed"
    }

    // ------------------------------------------------------------------
    // Benchmark strength (descriptive)
    // ------------------------------------------------------------------
    if `have_bstr' {
        display _newline as text "Benchmark strength (descriptive; no standard errors involved)"
        display as text "{hline 78}"
        if `have_obs' {
            local tlab = abbrev("`treat'", 16)
            local ylab = abbrev("`depvar'", 16)
            display as text "Benchmark: " as result "`bench_lab'"
            display as text _col(50) "Partial R2" _col(64) "|Partial corr.|"
            display as text "  with `tlab' | X" ///
                _col(51) as result %9.4f `r2dxj_x' _col(72) as result %6.3f sqrt(`r2dxj_x')
            if `r2dxj_s' < . {
                display as text "  with `tlab' | X, semi-weights" ///
                    _col(51) as result %9.4f `r2dxj_s' _col(72) as result %6.3f sqrt(`r2dxj_s')
            }
            display as text "  with `ylab' | `tlab', X" ///
                _col(51) as result %9.4f `r2yxj_dx' _col(72) as result %6.3f sqrt(`r2yxj_dx')
            display as text "{hline 78}"
        }
        if `r2dxj_s' < . {
            display as text "Implied strength of the omitted variable (bounds of Wainstein and Hazlett"
            display as text "2026, with semi-weights):"
        }
        else {
            display as text "Implied strength of the omitted variable (sensemakr bounds):"
        }
        display as text _col(6) "kd" _col(14) "ky" _col(22) "R2dz.x" _col(33) "R2yz.dx" ///
            _col(45) "Impact"
        forvalues i = 1/`n_kd' {
            display as result _col(3) %5.2f el(`bstr', `i', 1) _col(11) %5.2f el(`bstr', `i', 2) ///
                _col(22) %7.4f el(`bstr', `i', 3) _col(33) %7.4f el(`bstr', `i', 4) ///
                _col(45) %6.3f el(`bstr', `i', 8)
        }
        display as text "{hline 78}"
        display as text "Note: R2dz.x (R2yz.dx) = partial R2 of the omitted variable with the"
        display as text "      treatment given the covariates (with the outcome given treatment"
        display as text "      and covariates). Impact = product of its partial correlations with"
        display as text "      the outcome and with the treatment, both given the covariates only:"
        display as text "      the scale of the ITCV; signed so that the omitted variable biases"
        display as text "      the estimate away from zero. Descriptive only: independent of the"
        display as text "      variance estimator, and not a threshold."
    }
    else if !`program_mode' {
        display as text "Note: benchmark strength not available (sensemakr returned no e(bounds))"
    }

    // ------------------------------------------------------------------
    // Breakdown kd, robustness value, standard errors, ratio
    // ------------------------------------------------------------------
    if `do_new' {
        local pct = strofreal(100 * `alpha_c')

        if `do_bd' {
            display _newline as text "Breakdown kd (smallest kd at which the estimate is not significant at `pct'%;"
            display as text "benchmark: " as result "`bench_lab'" as text ", ky = kd)"
            display as text "{hline 78}"
            display as text "  Judged with the conventional SE (sensemakr's interval)" ///
                _col(62) as result %9.4f el(`nout', 1, 9)
            display as text "  Judged with the bootstrap test of the table" ///
                _col(62) as result %9.4f el(`nout', 1, 5)
            display as text "{hline 78}"
            if el(`nout', 1, 3) < . {
                display as text "Note: largest kd this benchmark allows: " as result %4.2f el(`nout', 1, 3) ///
                    as text " (implied R2dz.x reaches 1)."
            }
            if el(`nout', 1, 4) < el(`nout', 1, 3) {
                display as text "      From kd = " as result %4.2f el(`nout', 1, 4) ///
                    as text " the implied R2yz.dx exceeds 1 and is set to 1."
            }
            if el(`nout', 1, 8) == 1 {
                display as text "      Bootstrap: fewer than 10 usable replications."
            }
            else if el(`nout', 1, 8) == 2 {
                display as text "      Bootstrap: the estimate stays significant for every kd at which the"
                display as text "      benchmark gives a bound."
            }
            else if el(`nout', 1, 8) == 3 {
                display as text "      Bootstrap: too few replications have a bound at the kd where the"
                display as text "      estimate might stop being significant."
            }
            if el(`nout', 1, 9) < . & el(`nout', 1, 9) >= el(`nout', 1, 4) {
                display as text "      Conventional: where the implied R2yz.dx is set to 1 the conventional"
                display as text "      standard error is zero, and the value is the kd at which the adjusted"
                display as text "      estimate reaches zero."
            }
            if el(`nout', 1, 10) == 2 {
                display as text "      Conventional: the estimate stays significant for every kd at which"
                display as text "      the benchmark gives a bound."
            }
            if "`kd'" != "`ky'" {
                display as text "      The breakdown kd takes ky = kd; the call uses a different ky."
            }
            if el(`nout', 1, 5) < . & el(`nout', 1, 6) < el(`nout', 1, 7) {
                display as text "      At this kd " as result el(`nout', 1, 7) - el(`nout', 1, 6) as text " of " ///
                    as result el(`nout', 1, 7) as text " replications have no bound (their benchmark"
                display as text "      does not allow it) and are left out, as in the table."
            }
        }

        display _newline as text "Robustness value (omitted variable equally strong with treatment and outcome)"
        display as text "{hline 78}"
        if `q' == 1 {
            display as text "  Adjusted estimate = 0" _col(62) as result %9.4f `sm_rv_q'
        }
        else {
            display as text "  Adjusted estimate " as result %3.0f 100 * `q' as text "% lower" ///
                _col(62) as result %9.4f `sm_rv_q'
        }
        display as text "  Not significant at `pct'%, conventional SE (sensemakr)" ///
            _col(62) as result %9.4f `sm_rv_qa'
        display as text "  Not significant at `pct'%, bootstrap" _col(62) as result %9.4f el(`nout', 1, 1)
        display as text "{hline 78}"
        if `twoway' {
            display as text "Note: partial R2 of the omitted variable with the treatment and with the"
            display as text "      outcome. Bootstrap: smallest strength at which the two-way " ///
                cond(`tw_t', "t", "z") "-test stops"
            display as text "      rejecting."
        }
        else {
        display as text "Note: partial R2 of the omitted variable with the treatment and with the"
        display as text "      outcome. Bootstrap: smallest strength at which the bootstrap p-value"
        display as text "      reaches alpha."
        }
        if "`rv_note'" != "" {
            display as text "      `rv_note'"
        }

        if `have_sec' {
            local bre = (`tablebench' & "`fixbenchmark'" == "")
            display _newline as text "Standard errors of the adjusted estimate (closed form: `rob_type')"
            display as text "{hline `labwidth'}{c TT}{hline `rhs_width'}"
            if `bre' {
                display as text _col(`c_pipe') "{c |}" _col(`=`c_pipe'+4') "Bootstrap" _col(`=`c_pipe'+17') "Benchmark" ///
                    _col(`=`c_pipe'+32') "Conven-" _col(`=`c_pipe'+46') "Closed"
                display as text _col(`c_pipe') "{c |}" _col(`=`c_pipe'+17') "fixed" ///
                    _col(`=`c_pipe'+32') "tional" _col(`=`c_pipe'+46') "form"
            }
            else {
                display as text _col(`c_pipe') "{c |}" _col(`=`c_pipe'+4') "Bootstrap" ///
                    _col(`=`c_pipe'+32') "Conven-" _col(`=`c_pipe'+46') "Closed"
                display as text _col(`c_pipe') "{c |}" ///
                    _col(`=`c_pipe'+32') "tional" _col(`=`c_pipe'+46') "form"
            }
            display as text "{hline `labwidth'}{c +}{hline `rhs_width'}"
            local kd_counter = 1
            foreach kd_val in `kd_list' {
                if `n_kd' > 1 {
                    local rowlabel "`treat'_`kd_val'"
                }
                else {
                    local rowlabel "`treat'"
                }
                display as text "`rowlabel'" _col(`c_pipe') "{c |}" ///
                    _col(`=`c_pipe'+4') as result %9.0g el(`secmp', `kd_counter', 2) _continue
                if `bre' {
                    display _col(`=`c_pipe'+17') as result %9.0g el(`secmp', `kd_counter', 3) _continue
                }
                display _col(`=`c_pipe'+32') as result %9.0g el(`secmp', `kd_counter', 4) ///
                    _col(`=`c_pipe'+46') as result %9.0g el(`secmp', `kd_counter', 5)
                local ++kd_counter
            }
            display as text "{hline `labwidth'}{c BT}{hline `rhs_width'}"
            display as text "Note: Bootstrap: as in the table above."
            if `bre' {
                display as text "      Benchmark fixed: the bootstrap with the strength of the omitted"
                display as text "      variable held at its value in the original data, from the same"
                display as text "      replications."
            }
            display as text "      Conventional: sensemakr's adjusted standard error. Closed form: the"
            display as text "      robust standard error of the original fit, rescaled as in Wainstein and"
            display as text "      Hazlett (2026) on the assumption that the omitted variable shrinks every"
            display as text "      residual by the same proportion. The last two refer to the regression"
            display as text "      that would include the omitted variable, the bootstrap to the sampling"
            display as text "      variability of the adjusted estimate."
            if "`strata'" != "" {
                display as text "      The closed-form robust standard error ignores the strata."
            }
            if `twoway' {
                display as text "      Wainstein and Hazlett (2026) give the closed form for one cluster"
                display as text "      variable; its use with two-way clustering is an extension made here."
                if !`have_rat' {
                    display as text "      On these data the two-way closed form is not positive and is not"
                    display as text "      reported."
                }
            }
          if `have_rat' {

            local tlab = abbrev("`treat'", 16)
            display _newline as text "Robust-to-conventional ratio of the standard error of " as result "`tlab'" ///
                as text " (`rob_type'): " as result %6.4f `om'
            forvalues j = 1/`pool_n' {
                if el(`serat', `j', 1) < . {
                    display as text "  without " as result "`pool`j'_lab'" as text ": " as result %6.4f el(`serat', `j', 1) ///
                        as text " (change when it is restored: " ///
                        as result cond(el(`serat', `j', 2) >= 0, "+", "") %6.4f el(`serat', `j', 2) as text ")"
                }
            }
            display as text "Note: unadjusted regression. A ratio away from one means that robust and"
            display as text "      conventional inference already differ before any omitted variable is"
            display as text "      considered. The change shows how far restoring an observed covariate"
            display as text "      moves the ratio, a yardstick for what an omitted variable might do"
            display as text "      (Acedanski 2026)."
          }
        }
    }
    else if !`program_mode' {
        display as text "Note: robustness value, breakdown kd and standard-error comparison need the"
        display as text "      adjusted estimate (column 5 of boundsindex()) and are not available with"
        display as text "      the reduce option."
    }

    // ------------------------------------------------------------------
    // Contour plot of the bootstrap interval limit (or the estimate, or the
    // p-value) over the two partial R2 of the omitted variable, with that
    // strength held fixed across replications
    // ------------------------------------------------------------------
    if `do_contour' & !`do_new' {
        display as text "Note: contour() needs standard mode and the adjusted estimate; no plot drawn"
    }
    else if `do_contour' {
        local ct_mx = 0
        local ct_my = 0
        forvalues i = 1/`n_kd' {
            if el(`bstr', `i', 3) < . local ct_mx = max(`ct_mx', el(`bstr', `i', 3))
            if el(`bstr', `i', 4) < . local ct_my = max(`ct_my', el(`bstr', `i', 4))
        }
        if `ct_lim' == -1 local ct_lim = min(max(0.4, 1.2 * `ct_mx'), 0.99)
        if `ct_limy' == -1 local ct_limy = min(max(0.4, 1.2 * `ct_my'), 1)
        // percentiles as bootstrap computes them from the level
        local ct_lev = (1 - `alpha') * 100
        local ct_p1 = (100 - `ct_lev') / 2
        local ct_p2 = 100 - `ct_p1'
        local ct_which ""
        local ct_const = 0
        preserve
        quietly use `bsproc', clear
        local ct_how "percentile bootstrap"
        if `twoway' {
            local ct_how "two-way bootstrap"
            mata: bm_contour2("`o_est' `o_scale'", "`ct_value'", `ct_lim', `ct_limy', `ct_grid', `alpha_c', `tw_df')
        }
        else {
            mata: bm_contour("`o_est' `o_scale'", "`ct_value'", `ct_lim', `ct_limy', `ct_grid', `ct_p1', `ct_p2')
        }
        if "`ct_which'" == "" {
            display as text "Note: too few usable replications for a contour plot"
        }
        else {
            if `"`ct_save'"' != "" {
                quietly save `"`ct_save'"', replace
            }
            local ct_ci = round((1 - `alpha_c') * 100)
            if "`ct_which'" == "estimate" local ct_title "Adjusted estimate"
            if "`ct_which'" == "pvalue"   local ct_title "P-value of the adjusted estimate (`ct_how')"
            if "`ct_which'" == "lower"    local ct_title "Lower limit of the `ct_ci'% interval (`ct_how')"
            if "`ct_which'" == "upper"    local ct_title "Upper limit of the `ct_ci'% interval (`ct_how')"
            // where the bootstrap test stops rejecting: all pairs that share
            // the bias factor of the bootstrap robustness value
            local ct_rvline ""
            local ct_sub ""
            if el(`nout', 1, 1) > 0 & el(`nout', 1, 1) < 1 {
                local ct_bf2 = el(`nout', 1, 1)^2 / (1 - el(`nout', 1, 1))
                local ct_x0 = `ct_bf2' / (`ct_limy' + `ct_bf2')
                if `ct_x0' < `ct_lim' {
                    local ct_rvline "(function y = `ct_bf2' * (1 - x) / x, range(`ct_x0' `ct_lim') lcolor(red) lpattern(dash) lwidth(medthick))"
                    local ct_sub "Dashed line: from here on the bootstrap test is not significant at `pct'%"
                }
            }
            // the rows of the table
            local ct_pts ""
            local kd_counter = 1
            foreach kd_val in `kd_list' {
                if el(`bstr', `kd_counter', 3) < . & el(`bstr', `kd_counter', 4) < . {
                    local ct_px = el(`bstr', `kd_counter', 3)
                    local ct_py = el(`bstr', `kd_counter', 4)
                    local ct_pl "`kd_val'x `bench_lab'"
                    if !`tablebench' local ct_pl "kd = `kd_val'"
                    local ct_pts `"`ct_pts' `ct_py' `ct_px' "`ct_pl'""'
                }
                local ++kd_counter
            }
            local ct_ptplot ""
            if `"`ct_pts'"' != "" {
                local ct_ptplot `"(scatteri `ct_pts', msymbol(D) mcolor(navy) mlabcolor(navy) mlabsize(small) mlabposition(3))"'
            }
            local ct_note "Strength of the omitted variable held fixed across replications."
            if `tablebench' & "`fixbenchmark'" == "" {
                local ct_note "`ct_note' The table re-estimates the benchmark, so its interval differs."
            }
            if `ct_const' {
                quietly summarize z
                twoway (scatteri 0 0, msymbol(T) mcolor(black)) `ct_ptplot', ///
                    xscale(range(0 `ct_lim')) yscale(range(0 `ct_limy')) ///
                    xtitle("Partial R2 of the omitted variable with the treatment") ///
                    ytitle("Partial R2 of the omitted variable with the outcome") ///
                    title("`ct_title'", size(medsmall)) ///
                    subtitle("Constant over this range: `=strofreal(r(mean), "%9.4g")'", size(small)) ///
                    legend(off) note("`ct_note'", size(vsmall)) ///
                    graphregion(color(white)) bgcolor(white) name(bootmakr_contour, replace)
            }
            else {
                twoway (contourline z r2yz_dx r2dz_x, levels(`ct_levels') colorlines format(%6.3f)) ///
                    `ct_rvline' ///
                    (scatteri 0 0, msymbol(T) mcolor(black)) `ct_ptplot', ///
                    xtitle("Partial R2 of the omitted variable with the treatment") ///
                    ytitle("Partial R2 of the omitted variable with the outcome") ///
                    title("`ct_title'", size(medsmall)) subtitle("`ct_sub'", size(small) color(red)) ///
                    note("`ct_note'", size(vsmall)) legend(off) ///
                    graphregion(color(white)) bgcolor(white) name(bootmakr_contour, replace)
            }
        }
        restore
    }

    // Create plot if requested and multiple kd values
    if "`plot'" != "" & `n_kd' > 1 {
        quietly {
            preserve
            clear
            set obs `n_kd'

            gen kd_val = .
            gen estimate = .
            gen ci_lower = .
            gen ci_upper = .
            gen pvalue = .

            local row = 1
            foreach kd_val in `kd_list' {
                replace kd_val = `kd_val' in `row'
                replace estimate = `obs_coef`row'' in `row'
                replace ci_lower = `ci_lower`row'' in `row'
                replace ci_upper = `ci_upper`row'' in `row'
                replace pvalue = `pvalue`row'' in `row'
                local ++row
            }

            // Get min and max kd values for range
            summarize kd_val
            local kd_min = r(min)
            local kd_max = r(max)
            local kd_range = `kd_max' - `kd_min'
            local plot_min = `kd_min' - 0.05 * `kd_range'
            local plot_max = `kd_max' + 0.05 * `kd_range'
        }

        // Create y-axis title with treatment variable
        local ytitle_text "Adjusted Treatment Effect (`treat')"

        // Create x-axis title with benchmark variable(s)
        local bench_display ""
        if "`gbenchmark'" != "" {
            local bench_display "`gbenchmark'"
        }
        else if "`benchmark'" != "" {
            local bench_display "`benchmark'"
        }

        if "`bench_display'" != "" {
            local xtitle_text "Benchmark strength (`bench_display')"
        }
        else {
            local xtitle_text "Benchmark strength"
        }

        twoway (rspike ci_lower ci_upper kd_val, lcolor(navy) lwidth(medium)) ///
               (scatter estimate kd_val if pvalue < `alpha', msymbol(O) mcolor(navy) msize(large)) ///
               (scatter estimate kd_val if pvalue >= `alpha', msymbol(Oh) mcolor(navy) msize(large)) ///
               (function y=0, range(`plot_min' `plot_max') lcolor(gs8) lpattern(dash) lwidth(thin)), ///
            xtitle("`xtitle_text'") ///
            ytitle("`ytitle_text'") ///
            xlabel(`kd_list') ///
            legend(off) ///
            graphregion(color(white)) bgcolor(white) ///
            note("Note: `=round((1-`alpha')*100)'% confidence intervals based on `N_reps' bootstrap replications." ///
                 "Solid markers: p < `alpha'; hollow markers: p >= `alpha'.", size(vsmall))

        restore
    }
    else if "`plot'" != "" & `n_kd' == 1 {
        display as text "Note: Plot option requires multiple kd values"
    }

    // ========================================================================
    // Convergence diagnostics
    // ========================================================================

    if `do_converge' {
        // Display message before starting convergence analysis
        display _newline as text "Computing convergence statistics" _continue

        preserve
        quietly use `bsproc', clear

        // Keep only successful replications
        if `twoway' {
            // two-way: the three runs stay as they are; the first reps_i
            // rows of each run are used, missing ones left out (as in R)
            local total_reps = `N_ok1'
        }
        else {
        quietly keep if !missing(bound1_bs_1)
        local total_reps = _N
        }

        // Set up storage for convergence results
        tempname conv_results
        tempfile convdata
        postfile `conv_results' reps se pvalue using `convdata'

        // Loop over subsample sizes
        local counter = 0
        forvalues reps_i = `minreps'(`stepsize')`reps' {
            if `reps_i' <= `total_reps' {
                local ++counter

                // Print progress dot for each iteration
                display as text "." _continue

                if `twoway' {
                    forvalues d = 1/3 {
                        quietly summarize bound1_bs_1 if bm_dim == `d' & bm_rep <= `reps_i'
                        local tw_v`d' = r(Var)
                    }
                    local tw_v = `tw_v1' + `tw_v2' - `tw_v3'
                    if `tw_v' >= . | `tw_v' < 0 {
                        local tw_v = max(`tw_v1', `tw_v2')
                    }
                    local se_conv = sqrt(`tw_v')
                    if `tw_t' {
                        local pval_conv = 2 * ttail(`tw_df', abs(`obs_coef1' / `se_conv'))
                    }
                    else {
                        local pval_conv = 2 * normal(-abs(`obs_coef1' / `se_conv'))
                    }
                }
                else {
                // Compute SE from first `reps_i' observations
                quietly summarize bound1_bs_1 in 1/`reps_i'
                local se_conv = r(sd)

                // Compute p-value from first `reps_i' observations
                quietly count if bound1_bs_1 <= 0 in 1/`reps_i'
                local pL = r(N) / `reps_i'
                quietly count if bound1_bs_1 >= 0 in 1/`reps_i'
                local pR = r(N) / `reps_i'
                local pval_conv = 2 * min(`pL', `pR')
                }

                // Store results
                post `conv_results' (`reps_i') (`se_conv') (`pval_conv')
            }
        }

        postclose `conv_results'
        display ""  // New line after progress dots

        // Create histogram of bootstrap distribution before leaving this dataset
        // (two-way: the replications of the intersection run, as in R)
        if `twoway' {
            quietly keep if bm_dim == 3 & !missing(bound1_bs_1)
        }
        quietly summarize bound1_bs_1, detail
        local p50 = r(p50)
        local boot_mean = r(mean)
        local boot_sd = r(sd)

        // Create histogram
        twoway (histogram bound1_bs_1, freq color(navy%30) lcolor(navy)), ///
            xline(`obs_coef1', lcolor(black) lwidth(medium) lpattern(dash)) ///
            ytitle("") ///
            ylabel(none) ///
            xtitle("") ///
            legend(off) ///
            graphregion(color(white)) bgcolor(white) ///
            name(boot_hist, replace)

        restore

        // Load convergence results
        preserve
        quietly use `convdata', clear

        // Create convergence plots
        graph twoway ///
            (scatter se reps, mcolor(navy) msize(medium)) ///
            (line se reps, lcolor(navy) lpattern(dash) lwidth(medium)), ///
            ytitle("Standard Error") ///
            xtitle("") ///
            legend(off) ///
            graphregion(color(white)) bgcolor(white) ///
            name(se_conv, replace)

        graph twoway ///
            (scatter pvalue reps, mcolor(maroon) msize(medium)) ///
            (line pvalue reps, lcolor(maroon) lpattern(dash) lwidth(medium)), ///
            xtitle("Number of Bootstrap Replications") ///
            ytitle("Two-sided P-value") ///
            legend(off) ///
            graphregion(color(white)) bgcolor(white) ///
            name(pval_conv, replace)

        // Combine all three figures
        graph combine boot_hist se_conv pval_conv, ///
            rows(3) ///
            graphregion(color(white)) ///
            name(convergence_combined, replace)

        // Compute convergence statistics
        quietly {
            // Overall statistics
            summarize se
            local se_mean = r(mean)
            local se_range = r(max) - r(min)
            local se_cv = (r(sd) / r(mean)) * 100

            summarize pvalue
            local p_mean = r(mean)
            local p_range = r(max) - r(min)
            local p_cv = (r(sd) / r(mean)) * 100

            // Statistics for upper threshold - use threshold directly now
            summarize se if reps >= `threshold'
            local se_range_high = r(max) - r(min)
            local se_cv_high = (r(sd) / r(mean)) * 100

            summarize pvalue if reps >= `threshold'
            local p_range_high = r(max) - r(min)
            local p_cv_high = (r(sd) / r(mean)) * 100
        }

        // Display Stata-style summary table with narrow columns
        display as text "{hline 78}"
        display as text "Bootstrap convergence diagnostics"
        display as text "Reps: `minreps'(`stepsize')`reps'"
        display as text "{hline 78}"
        display as text "Summary across replication counts"
        display as text _col(15) "{c |}" _col(20) "Mean" _col(30) "Range" _col(42) "CV%" ///
            _col(52) "Range" _col(64) "CV%"
        display as text _col(15) "{c |}" _col(20) "(all)" _col(30) "(all)" _col(41) "(all)" ///
            _col(51) "(>=`threshold')" _col(62) "(>=`threshold')"
        display as text "{hline 14}{c +}{hline 63}"

        // Standard error row
        display as text "Std. error" _col(15) "{c |}" ///
            _col(18) as result %8.4f `se_mean' ///
            _col(28) as result %8.4f `se_range' ///
            _col(40) as result %6.2f `se_cv' ///
            _col(50) as result %8.4f `se_range_high' ///
            _col(62) as result %6.2f `se_cv_high'

        // P-value row
        display as text "P-value" _col(15) "{c |}" ///
            _col(18) as result %8.4f `p_mean' ///
            _col(28) as result %8.4f `p_range' ///
            _col(40) as result %6.2f `p_cv' ///
            _col(50) as result %8.4f `p_range_high' ///
            _col(62) as result %6.2f `p_cv_high'

        display as text "{hline 78}"
        display as text "Note: CV% = Coefficient of variation (standard deviation / mean x 100)"
        display as text "      (all) = statistics across all replication counts"
        display as text "      (>=`threshold') = statistics for replication counts >= `threshold'"

        // Save convergence data if requested
        if "`savedata'" != "" {
            quietly save "`savedata'", replace
            display as text _newline "Convergence data saved to: `savedata'.dta"
        }

        restore

        // Add convergence statistics to return
        return scalar conv_se_mean = `se_mean'
        return scalar conv_se_range = `se_range'
        return scalar conv_se_cv = `se_cv'
        return scalar conv_se_range_high = `se_range_high'
        return scalar conv_se_cv_high = `se_cv_high'
        return scalar conv_p_mean = `p_mean'
        return scalar conv_p_range = `p_range'
        return scalar conv_p_cv = `p_cv'
        return scalar conv_p_range_high = `p_range_high'
        return scalar conv_p_cv_high = `p_cv_high'
        return scalar conv_thresh_reps = `threshold'
        return scalar boot_mean = `boot_mean'
        return scalar boot_sd = `boot_sd'
    }

    // Return results (for first kd value, or create matrices for all)
    return clear
    return scalar N = `N'
    return scalar N_reps = `N_reps'
    return scalar N_successful = `N_successful'
    if `twoway' {
        return scalar N_clust1 = `N_clust1'
        return scalar N_clust2 = `N_clust2'
        return scalar N_clust12 = `N_clust3'
        return scalar N_fail = `N_misreps'
        return scalar var_neg_fix = `tw_negfix'
        if `tw_t' {
            return scalar crit_df = `tw_df'
        }
        return local twoway_crit = cond(`tw_t', "t", "normal")
        return local method "cgm_twoway"
        return matrix twoway = `twm'
    }
    else if "`cluster'" != "" {
        return scalar N_clust = `N_clust'
    }

    // Return scalars for first kd value
    return scalar estimate = `obs_coef1'
    return scalar se = `se_boot1'
    return scalar ci_lower = `ci_lower1'
    return scalar ci_upper = `ci_upper1'
    return scalar p = `pvalue1'

    // Benchmark strength (descriptive)
    if `have_obs' {
        return scalar r2dxj_x  = `r2dxj_x'
        return scalar r2yxj_dx = `r2yxj_dx'
    }
    if `have_bstr' {
        return scalar r2dz_x  = el(`bstr', 1, 3)
        return scalar r2yz_dx = el(`bstr', 1, 4)
        return scalar impact  = `impact1'
        return matrix benchmark_strength = `bstr'
    }
    if `r_yd_x' < . {
        return scalar r_yd_x = `r_yd_x'
    }

    // Results added after 1.2.0
    if `do_new' {
        return scalar coef       = `o_est'
        return scalar scale      = `o_scale'
        return scalar rv_q       = `sm_rv_q'
        return scalar rv_qa      = `sm_rv_qa'
        return scalar rv_qa_boot = el(`nout', 1, 1)
        return scalar rv_n_used  = el(`nout', 1, 2)
        if `do_bd' {
            return scalar kd_breakdown      = el(`nout', 1, 5)
            return scalar kd_breakdown_conv = el(`nout', 1, 9)
            return scalar kd_limit          = el(`nout', 1, 3)
            return scalar kd_max            = el(`nout', 1, 4)
            return scalar kd_n_used         = el(`nout', 1, 6)
            return scalar kd_n_reps         = el(`nout', 1, 7)
            return scalar n_capped          = `ncap'
            return local breakdown_benchmark "`bench_lab'"
        }
        if `have_sec' {
            return scalar se_conv      = `se_c'
            return scalar se_robust    = `se_r'
            if `have_rat' {
                return scalar se_ratio     = `om'
                return scalar se_ratio_cap = `om_cap'
            }
            return local robust_type "`rob_type'"
            return matrix se_compare = `secmp'
            if `pool_n' > 0 & `have_rat' {
                return matrix se_ratio_bench = `serat'
            }
        }
    }
    if !`program_mode' {
        if `r2dxj_s' < . {
            return scalar r2dxj_x_semi = `r2dxj_s'
        }
    }

    // Return matrix with all results if multiple kd
    if `n_kd' > 1 {
        tempname results
        matrix `results' = J(`n_kd', 6, .)
        matrix colnames `results' = estimate se ci_lower ci_upper pvalue N_ok

        local row_counter = 1
        foreach kd_val in `kd_list' {
            matrix `results'[`row_counter', 1] = `obs_coef`row_counter''
            matrix `results'[`row_counter', 2] = `se_boot`row_counter''
            matrix `results'[`row_counter', 3] = `ci_lower`row_counter''
            matrix `results'[`row_counter', 4] = `ci_upper`row_counter''
            matrix `results'[`row_counter', 5] = `pvalue`row_counter''
            matrix `results'[`row_counter', 6] = `N_ok`row_counter''
            local ++row_counter
        }

        return matrix results = `results'
    }

    // Add convergence statistics to return if ran (only add if converge was run)
    if `do_converge' {
        return scalar conv_se_mean = `se_mean'
        return scalar conv_se_range = `se_range'
        return scalar conv_se_cv = `se_cv'
        return scalar conv_se_range_high = `se_range_high'
        return scalar conv_se_cv_high = `se_cv_high'
        return scalar conv_p_mean = `p_mean'
        return scalar conv_p_range = `p_range'
        return scalar conv_p_cv = `p_cv'
        return scalar conv_p_range_high = `p_range_high'
        return scalar conv_p_cv_high = `p_cv_high'
        return scalar conv_thresh_reps = `threshold'
        return scalar boot_mean = `boot_mean'
        return scalar boot_sd = `boot_sd'
    }

    // Return matrix
    if `twoway' {
        return matrix ci_twoway = ci_twoway
    }
    else {
        return matrix ci_percentile = ci_percentile
    }
end

* Number of clusters among the rows in the sample: distinct values of one
* variable, or distinct pairs of two. The order of the data is restored.
program define _bm_nclust, rclass sortpreserve
    version 14.0
    syntax varlist(min=1 max=2), touse(varname)
    tempvar f
    quietly bysort `touse' `varlist': generate byte `f' = (_n == 1) & `touse'
    quietly count if `f'
    return scalar n = r(N)
end

* Identifier of the intersection of two cluster variables (1, 2, ...) among
* the rows in the sample. The order of the data is restored.
program define _bm_group, sortpreserve
    version 14.0
    syntax varlist(min=2 max=2), touse(varname) GENerate(name)
    tempvar f
    quietly bysort `touse' `varlist': generate byte `f' = (_n == 1) & `touse'
    quietly generate long `generate' = sum(`f') if `touse'
end

* Two-way CR1 standard error of the treatment coefficient: the CR1 variances
* with the first and with the second cluster variable minus that with their
* intersection, each with Stata's own correction G/(G-1) * (n-1)/(n-k).
* r(se) is missing if the combination is not positive or a variance could
* not be computed.
program define _bm_cr2, rclass
    version 14.0
    syntax , cmd(string asis) treat(string) c1(varname) c2(varname) c12(varname)
    tempname v v1
    scalar `v' = 0
    local j = 0
    foreach c in `c1' `c2' `c12' {
        local ++j
        scalar `v1' = .
        capture quietly regress `cmd', vce(cluster `c')
        if _rc == 0 {
            capture scalar `v1' = _se[`treat']^2
        }
        scalar `v' = `v' + cond(`j' == 3, -1, 1) * `v1'
    }
    return scalar v = `v'
    return scalar se = cond(`v' > 0 & `v' < ., sqrt(`v'), .)
end

* ==========================================================================
* Mata: quantities computed from the stored replications
* ==========================================================================
* For every replication the file of replications holds the unadjusted
* coefficient of the treatment (est), its scale = se * sqrt(dof), and the two
* partial R2 of the benchmark the table refers to (r2d with the treatment,
* r2y with the outcome; with semi-weights also r2s). The bias-adjusted
* estimate is
*     sign(est) * (|est| - scale * bf),   bf = sqrt(r2yz * r2dz / (1 - r2dz)),
* and the bound (r2dz, r2yz) is a closed form in kd and the benchmark's
* partial R2, so the adjusted estimate of every replication can be evaluated
* at any kd, or at any strength, without refitting.
version 14.0
mata:

// Implied partial R2 of the omitted variable with the outcome, before it is
// limited to 1, and with the treatment (r2dz); missing where the benchmark
// does not allow the kd (the implied r2dz reaches 1). The bound is that of
// Cinelli and Hazlett (2020) and, with r2s different from r2d, of Wainstein
// and Hazlett (2026, equations 25 and 26).
real scalar bm_raw(real scalar r2d, real scalar r2y, real scalar r2s,
                   real scalar k, real scalar ky, real scalar r2dz)
{
    real scalar dz, zx, raw

    r2dz = .
    if (r2d >= . | r2y >= . | r2s >= . | k >= . | ky >= .) return(.)
    if (r2d < 0 | r2d >= 1 | r2y < 0 | r2y > 1 | r2s < 0 | r2s > 1 | k < 0) return(.)
    if (r2s > 0) {
        if (k >= (1 - r2d)/r2s) return(.)
    }
    dz = k*r2s/(1 - r2d)
    zx = k*(r2s*r2d)/((1 - k*r2s)*(1 - r2d))
    if (dz >= 1 | zx >= 1 | zx < 0) return(.)
    raw = ((sqrt(ky) + sqrt(zx))/sqrt(1 - zx))^2*(r2y/(1 - r2y))
    if (raw >= .) raw = maxdouble()
    r2dz = dz
    return(raw)
}

// Bias factor of an omitted variable k times as strong as the benchmark
// (ky on the outcome side); missing where the benchmark does not allow the
// kd. Where the implied r2yz exceeds 1 it is set to 1, as sensemakr for R
// does (sensemakr for Stata stops there); bootmakr_fit does the same in the
// table.
real scalar bm_bf1(real scalar r2d, real scalar r2y, real scalar r2s,
                   real scalar k, real scalar ky, real scalar r2dz, real scalar r2yz)
{
    real scalar dz, raw

    r2dz = .
    r2yz = .
    raw = bm_raw(r2d, r2y, r2s, k, ky, dz)
    if (raw >= .) return(.)
    if (raw > 1) raw = 1
    r2dz = dz
    r2yz = raw
    return(sqrt(raw*dz/(1 - dz)))
}

// kd from which the implied r2yz exceeds 1 and is set to 1; `lim' if that
// does not happen below the limit, missing if there is no bound at all.
// `last' is the kd bm_lim1() returns as the last one with a bound.
real scalar bm_capk(real scalar r2d, real scalar r2y, real scalar r2s,
                    real scalar lim, real scalar last)
{
    real scalar lo, hi, mid, a, i

    if (last >= .) return(.)
    if (bm_raw(r2d, r2y, r2s, last, last, a) <= 1) return(lim)
    lo = 0
    hi = last
    for (i = 1; i <= 2000; i++) {
        mid = (lo + hi)/2
        if (mid <= lo | mid >= hi) break
        if (bm_raw(r2d, r2y, r2s, mid, mid, a) <= 1) lo = mid
        else hi = mid
    }
    return(hi)
}

// Largest kd with a bound: the bound exists below the value returned and
// not at or above it (missing: no limit). `last' is a kd at which the bound
// still exists, as close to the limit as doubles allow. Since the implied
// r2yz is limited to 1, this is the kd at which the implied r2dz reaches 1.
real scalar bm_lim1(real scalar r2d, real scalar r2y, real scalar r2s, real scalar last)
{
    real scalar limd, lo, hi, mid, a, b, i

    last = .
    if (bm_bf1(r2d, r2y, r2s, 0, 0, a, b) >= .) return(0)
    limd = (r2s > 0 ? (1 - r2d)/r2s : .)
    if (limd < .) {
        hi = limd*(1 - 1e-12)
        if (bm_bf1(r2d, r2y, r2s, hi, hi, a, b) < .) {
            last = hi
            return(limd)
        }
    }
    else {
        hi = 1
        while (bm_bf1(r2d, r2y, r2s, hi, hi, a, b) < . & hi < 1e12) hi = 2*hi
        if (bm_bf1(r2d, r2y, r2s, hi, hi, a, b) < .) {
            last = hi
            return(.)
        }
    }
    lo = 0
    for (i = 1; i <= 2000; i++) {
        mid = (lo + hi)/2
        if (mid <= lo | mid >= hi) break
        if (bm_bf1(r2d, r2y, r2s, mid, mid, a, b) < .) lo = mid
        else hi = mid
    }
    last = lo
    return(hi)
}

// kd at which the adjusted estimate reaches zero: the upper end of the final
// bisection bracket, where it is at or just beyond zero. Missing if it does
// not get there while a bound exists.
real scalar bm_cross1(real scalar e, real scalar s, real scalar r2d, real scalar r2y,
                      real scalar r2s, real scalar last)
{
    real scalar lo, hi, mid, g, a, b, i

    if (last >= .) return(.)
    g = abs(e) - s*bm_bf1(r2d, r2y, r2s, last, last, a, b)
    if (g >= . | g > 0) return(.)
    lo = 0
    hi = last
    for (i = 1; i <= 200; i++) {
        mid = (lo + hi)/2
        if (mid <= lo | mid >= hi) break
        g = abs(e) - s*bm_bf1(r2d, r2y, r2s, mid, mid, a, b)
        if (g <= 0) hi = mid
        else lo = mid
    }
    return(hi)
}

// Bootstrap robustness value: the smallest r, with r2dz = r2yz = r, from
// which the percentile p-value of the adjusted estimate,
// 2 * min(share <= 0, share >= 0), is at least alpha. At equal strength the
// bias factor is r / sqrt(1 - r), and a replication's adjusted estimate is
// zero at r = 2 f2 / (sqrt(f2^2 + 4 f2) + f2), f2 = (est / scale)^2. The
// p-value changes only at these points, so the search over them is exact.
// As in the table, the adjustment follows the sign of the coefficient in
// each replication, so both tails are counted.
real scalar bm_rv_boot(real colvector E0, real colvector S0, real scalar alpha, real scalar nused)
{
    real colvector ok, e, s, f2, cr, cpos, cneg, cand
    real scalar B, n0, j, c, ple, nle, nle0, nge0

    nused = sum((E0 :< .) :& (S0 :< .))
    ok = (E0 :< .) :& (S0 :< .) :& (S0 :> 0)
    e = select(E0, ok)
    s = select(S0, ok)
    B = rows(e)
    if (B < 10) return(.)
    if (2*min((sum(e :<= 0)/B, sum(e :>= 0)/B)) >= alpha) return(0)
    f2 = (e :/ s):^2
    cr = 2*f2 :/ (sqrt(f2:^2 + 4*f2) + f2)
    cpos = select(cr, e :> 0)
    cneg = select(cr, e :< 0)
    n0 = sum(e :== 0)
    cand = uniqrows(select(cr, e :!= 0))
    for (j = 1; j <= rows(cand); j++) {
        c = cand[j]
        ple = (rows(cpos) > 0 ? sum(cpos :<= c) : 0)
        nle = (rows(cneg) > 0 ? sum(cneg :<= c) : 0)
        nle0 = ple + (rows(cneg) - nle) + n0
        nge0 = (rows(cpos) - ple) + nle + n0
        if (2*min((nle0/B, nge0/B)) >= alpha) return(c)
    }
    return(.)
}

// Breakdown kd, percentile bootstrap: the smallest kd (ky = kd) from which
// the p-value of the table, taken over the replications that have a bound
// at that kd, is at least alpha. The p-value changes only where a
// replication's adjusted estimate crosses zero or where a replication
// reaches its own limit (implied r2dz at 1) and drops out, so the search
// over those points is exact. This is .breakdown_percentile() of the R
// package. Returns (kd, replications used at that kd, usable replications,
// code): code 0 found, 1 fewer than 10 usable replications, 2 significant
// for every kd below klimit, 3 fewer than 10 replications with a bound at
// the kd in question.
real rowvector bm_breakdown(real colvector E0, real colvector S0, real colvector D0,
                            real colvector Y0, real colvector Z0, real scalar alpha,
                            real scalar klimit)
{
    real colvector ok, e, s, d, y, z, lim, cross, cand, pos, neg, zer
    real scalar B, i, j, c, last, nlim, nvalid, cp, cn, lp, ln, lz, nle0, nge0, p

    ok = (E0 :< .) :& (S0 :< .) :& (S0 :> 0) :& (D0 :< .) :& (Y0 :< .) :& (Z0 :< .) :&
         (D0 :>= 0) :& (D0 :< 1) :& (Y0 :>= 0) :& (Y0 :<= 1) :& (Z0 :>= 0) :& (Z0 :<= 1)
    e = select(E0, ok); s = select(S0, ok)
    d = select(D0, ok); y = select(Y0, ok); z = select(Z0, ok)
    B = rows(e)
    if (B < 10) return((., ., B, 1))
    if (2*min((sum(e :<= 0)/B, sum(e :>= 0)/B)) >= alpha) return((0, B, B, 0))

    lim = J(B, 1, .)
    cross = J(B, 1, .)
    for (i = 1; i <= B; i++) {
        lim[i] = bm_lim1(d[i], y[i], z[i], last)
        cross[i] = bm_cross1(e[i], s[i], d[i], y[i], z[i], last)
        if (cross[i] > lim[i]) cross[i] = lim[i]
    }
    cand = select(cross, cross :< .) \ select(lim, lim :< .)
    if (rows(cand) > 0) cand = select(cand, cand :< klimit)
    if (rows(cand) == 0) return((., ., B, 2))
    cand = uniqrows(cand)

    pos = e :> 0; neg = e :< 0; zer = e :== 0
    for (j = 1; j <= rows(cand); j++) {
        c = cand[j]
        nlim = sum(lim :<= c)
        nvalid = B - nlim
        cp = sum(pos :& (cross :<= c)); lp = sum(pos :& (lim :<= c))
        cn = sum(neg :& (cross :<= c)); ln = sum(neg :& (lim :<= c))
        lz = sum(zer :& (lim :<= c))
        nle0 = (cp - lp) + (sum(neg) - cn) + (sum(zer) - lz)
        nge0 = (sum(pos) - cp) + (cn - ln) + (sum(zer) - lz)
        if (nvalid < 10) return((., ., B, 3))
        p = 2*min((nle0/nvalid, nge0/nvalid))
        if (p >= alpha) return((c, nvalid, B, 0))
    }
    return((., ., B, 2))
}

// t statistic of the adjusted estimate minus the critical value, judged as
// sensemakr for Stata judges it: adjusted standard error
// sqrt((1 - r2yz) / (1 - r2dz)) * se * sqrt(dof / (dof - 1)), and a t
// critical value with dof - 1 degrees of freedom (the regression that
// includes the omitted variable has one fewer). bootmakr for R does the
// same; the interval sensemakr for R prints takes dof degrees of freedom.
// Where r2yz is set to 1 the adjusted standard error is zero: the estimate
// then counts as significant until it has reached zero (at or beyond zero,
// not exactly zero, which would be an accident of rounding), as in the R
// package. The search below ends at the kd at which the adjusted estimate
// reaches zero, so in that case this kd is returned.
real scalar bm_hconv(real scalar k, real scalar e, real scalar s, real scalar dof,
                     real scalar r2d, real scalar r2y, real scalar r2s, real scalar tcrit)
{
    real scalar bf, dz, yz, se, a

    bf = bm_bf1(r2d, r2y, r2s, k, k, dz, yz)
    if (bf >= .) return(.)
    a = abs(e) - s*bf
    se = sqrt((1 - yz)/(1 - dz))*s/sqrt(dof)*sqrt(dof/(dof - 1))
    if (se >= . | se <= 0) return(a <= 0 ? -tcrit : maxdouble())
    return(abs(a)/se - tcrit)
}

// Breakdown kd under the conventional standard error: the first kd at which
// that t statistic falls to the critical value. A grid of 401 points up to
// the kd at which the adjusted estimate is zero locates the first crossing
// (the statistic need not be monotone), bisection refines it. code 0 found,
// 2 never, 3 no bound, 9 not computable.
real scalar bm_bd_conv(real scalar e, real scalar s, real scalar dof, real scalar r2d,
                       real scalar r2y, real scalar r2s, real scalar alpha,
                       real scalar last, real scalar code)
{
    real scalar upper, tcrit, n, i, k, kprev, h, lo, hi, mid, hm, it, by

    code = 9
    if (e >= . | s >= . | dof >= . | dof < 3 | last >= .) return(.)
    upper = bm_cross1(e, s, r2d, r2y, r2s, last)
    if (upper >= .) {
        code = 2
        return(.)
    }
    tcrit = invttail(dof - 1, alpha/2)
    n = 401
    by = upper/(n - 1)
    kprev = 0
    for (i = 1; i <= n; i++) {
        // the last point is `upper' itself, where the adjusted estimate is
        // zero (R's seq() ends there too)
        k = (i == n ? upper : (i - 1)*by)
        h = bm_hconv(k, e, s, dof, r2d, r2y, r2s, tcrit)
        if (h >= .) {
            code = 3
            return(.)
        }
        if (h <= 0) {
            code = 0
            if (i == 1) return(0)
            lo = kprev
            hi = k
            for (it = 1; it <= 200; it++) {
                mid = (lo + hi)/2
                if (mid <= lo | mid >= hi) break
                hm = bm_hconv(mid, e, s, dof, r2d, r2y, r2s, tcrit)
                if (hm <= 0) hi = mid
                else lo = mid
            }
            return(hi)
        }
        kprev = k
    }
    code = 2
    return(.)
}

// Entry point. `snames' names the Stata scalars holding est, scale, dof,
// r2d, r2y and r2s of the original fit; the replications are the data in
// memory. Leaves in the Stata matrix `outname'
//   1 bootstrap robustness value    2 replications behind it
//   3 largest kd (r2dz reaches 1)   4 kd from which r2yz is set to 1
//   5 breakdown kd, bootstrap       6 replications with a bound at that kd
//   7 usable replications           8 code of bm_breakdown()
//   9 breakdown kd, conventional   10 code of bm_bd_conv()
// and in `sefixname' the bootstrap standard error of the adjusted estimate
// at each bias factor in `bfname', held fixed across replications.
void bm_compute(string scalar snames, real scalar alpha, real scalar dobench,
                real scalar hassemi, string scalar bfname, string scalar outname,
                string scalar sefixname)
{
    string rowvector tok
    real scalar oe, os, odof, od, oy, oz, nused, lim, last, code, i
    real colvector E, S, D, Y, Z, bf, sefix, a
    real rowvector out, bd

    tok = tokens(snames)
    oe = st_numscalar(tok[1]); os = st_numscalar(tok[2]); odof = st_numscalar(tok[3])
    od = st_numscalar(tok[4]); oy = st_numscalar(tok[5]); oz = st_numscalar(tok[6])
    E = st_data(., "est_bs_1")
    S = st_data(., "scale_bs_1")
    out = J(1, 10, .)

    out[1] = bm_rv_boot(E, S, alpha, nused)
    out[2] = nused

    bf = st_matrix(bfname)
    sefix = J(rows(bf), 1, .)
    for (i = 1; i <= rows(bf); i++) {
        if (bf[i] < .) {
            a = sign(E) :* (abs(E) - S*bf[i])
            a = select(a, a :< .)
            if (rows(a) >= 10) sefix[i] = sqrt(variance(a))
        }
    }
    st_matrix(sefixname, sefix)

    if (dobench) {
        D = st_data(., "r2dxj_x_bs_1")
        Y = st_data(., "r2yxj_dx_bs_1")
        Z = (hassemi ? st_data(., "r2dxj_x_semi_bs_1") : D)
        lim = bm_lim1(od, oy, oz, last)
        out[3] = (oz > 0 ? (1 - od)/oz : .)
        out[4] = bm_capk(od, oy, oz, lim, last)
        bd = bm_breakdown(E, S, D, Y, Z, alpha, lim)
        out[5] = bd[1]; out[6] = bd[2]; out[7] = bd[3]; out[8] = bd[4]
        out[9] = bm_bd_conv(oe, os, odof, od, oy, oz, alpha, last, code)
        out[10] = code
    }
    st_matrix(outname, out)
}

// Percentile as Stata computes it (_pctile, which bootstrap uses): with
// P = n p / 100, the average of x[P] and x[P+1] if P is an integer and
// x[floor(P) + 1] otherwise. `a' must be sorted.
real scalar bm_pctile(real colvector a, real scalar p)
{
    real scalar n, P, i

    n = rows(a)
    P = n*p/100
    if (abs(P - round(P)) < 1e-9) {
        i = round(P)
        if (i < 1) return(a[1])
        if (i >= n) return(a[n])
        return((a[i] + a[i + 1])/2)
    }
    i = floor(P) + 1
    if (i > n) i = n
    return(a[i])
}

// Contour surface. For a given strength the adjusted estimate depends on
// the two partial R2 only through the bias factor, so estimate, percentile
// interval and p-value are computed on 400 bias factors from the stored
// coefficient and scale of every replication and interpolated onto the
// grid. Replaces the data in memory by the grid (r2dz_x, r2yz_dx, z) and
// sets the locals ct_which (estimate, pvalue, lower or upper) and ct_const.
void bm_contour(string scalar snames, string scalar value, real scalar lim,
                real scalar limy, real scalar grid, real scalar p1, real scalar p2)
{
    string rowvector tok
    real scalar oe, os, B, nb, bfmax, j, i, col, r, bf, pos, lo, fr
    real colvector E, S, ok, e, s, a, x, y, bfs
    real matrix cv, Z
    real rowvector idx

    tok = tokens(snames)
    oe = st_numscalar(tok[1]); os = st_numscalar(tok[2])
    E = st_data(., "est_bs_1")
    S = st_data(., "scale_bs_1")
    ok = (E :< .) :& (S :< .)
    e = select(E, ok)
    s = select(S, ok)
    B = rows(e)
    if (B < 10) return

    x = (0::(grid - 1))*(lim/(grid - 1))
    y = (0::(grid - 1))*(limy/(grid - 1))
    bfmax = sqrt(lim/(1 - lim)*limy)
    nb = 400
    bfs = (0::(nb - 1))*(bfmax/(nb - 1))
    cv = J(nb, 4, .)
    for (j = 1; j <= nb; j++) {
        a = sort(sign(e) :* (abs(e) - s*bfs[j]), 1)
        cv[j, 1] = sign(oe)*(abs(oe) - os*bfs[j])
        cv[j, 2] = bm_pctile(a, p1)
        cv[j, 3] = bm_pctile(a, p2)
        cv[j, 4] = 2*min((sum(a :<= 0)/B, sum(a :>= 0)/B))
    }
    if (value == "estimate") {
        col = 1
        st_local("ct_which", "estimate")
    }
    else if (value == "pvalue") {
        col = 4
        st_local("ct_which", "pvalue")
    }
    else if (cv[1, 1] < 0) {
        col = 3
        st_local("ct_which", "upper")
    }
    else {
        col = 2
        st_local("ct_which", "lower")
    }

    Z = J(grid*grid, 3, .)
    r = 0
    for (i = 1; i <= grid; i++) {
        for (j = 1; j <= grid; j++) {
            r++
            bf = sqrt(x[i]/(1 - x[i])*y[j])
            pos = (bfmax > 0 ? bf/bfmax*(nb - 1) : 0)
            lo = floor(pos)
            if (lo >= nb - 1) Z[r, 3] = cv[nb, col]
            else {
                fr = pos - lo
                Z[r, 3] = cv[lo + 1, col] + fr*(cv[lo + 2, col] - cv[lo + 1, col])
            }
            Z[r, 1] = x[i]
            Z[r, 2] = y[j]
        }
    }
    st_local("ct_const", strofreal(min(Z[., 3]) == max(Z[., 3])))
    st_dropvar(.)
    idx = st_addvar("double", ("r2dz_x", "r2yz_dx", "z"))
    st_addobs(rows(Z))
    st_store(., idx, Z)
}

// ==========================================================================
// Two-way clustering (two cluster variables). The data in memory hold the
// replications of three bootstrap runs, bm_dim = 1 (clusters of the first
// variable, G), 2 (of the second, H) and 3 (of their intersection, GH). The
// variance of the adjusted estimate is V_G + V_H - V_GH (Cameron, Gelbach
// and Miller 2011). These functions follow the R package: .compute_twoway_stats,
// .bootstrap_rv_twoway, .breakdown_twoway, .fixed_strength_se,
// .strength_curve. Where R refines a bracket with uniroot, bisection is
// used here.
// ==========================================================================

// Two-sided critical value and p-value: normal, or t if df is not missing
real scalar bm_tw_crit(real scalar alpha, real scalar df)
{
    return(df < . ? invttail(df, alpha/2) : invnormal(1 - alpha/2))
}

real scalar bm_tw_pval(real scalar est, real scalar se, real scalar df)
{
    real scalar z

    if (est >= . | se >= .) return(.)
    if (se == 0) return(est == 0 ? . : 0)
    z = abs(est/se)
    return(df < . ? 2*ttail(df, z) : 2*normal(-z))
}

// V_G + V_H - V_GH, and max(V_G, V_H) where that is missing or negative
// (the silent fallback of the robustness value, the breakdown kd and the
// fixed-strength standard error in R; the table has its own, with a warning)
real scalar bm_tw_v2(real scalar vg, real scalar vh, real scalar vgh)
{
    real scalar v2

    v2 = vg + vh - vgh
    if (v2 >= . | v2 < 0) v2 = max((vg, vh))
    return(v2)
}

// Table: for each kd the standard error, interval and p-value, the three
// variances, whether the fallback was used, and the replications behind
// each variance. Fewer than 10 replications in a run leave the row empty.
void bm_tw_table(real scalar nkd, string scalar bname, real scalar alpha,
                 real scalar df, string scalar outname)
{
    real matrix out
    real rowvector b, vv, nn
    real colvector dim, x, v
    real scalar i, d, crit, v2, se, est

    b = st_matrix(bname)
    dim = st_data(., "bm_dim")
    crit = bm_tw_crit(alpha, df)
    out = J(nkd, 11, .)
    for (i = 1; i <= nkd; i++) {
        x = st_data(., "bound" + strofreal(i) + "_bs_1")
        vv = J(1, 3, .)
        nn = J(1, 3, 0)
        for (d = 1; d <= 3; d++) {
            v = select(x, (dim :== d) :& (x :< .))
            nn[d] = rows(v)
            if (rows(v) >= 2) vv[d] = variance(v)
        }
        out[i, 9] = nn[1]; out[i, 10] = nn[2]; out[i, 11] = nn[3]
        if (min(nn) < 10) continue
        out[i, 8] = 0
        v2 = vv[1] + vv[2] - vv[3]
        if (v2 < . & v2 < 0) {
            v2 = max((vv[1], vv[2]))
            out[i, 8] = 1
        }
        se = sqrt(v2)
        est = b[i]
        out[i, 1] = se
        out[i, 2] = est - crit*se
        out[i, 3] = est + crit*se
        out[i, 4] = bm_tw_pval(est, se, df)
        out[i, 5] = vv[1]; out[i, 6] = vv[2]; out[i, 7] = vv[3]
    }
    st_matrix(outname, out)
}

// Adjusted estimates of the replications in M (columns: coefficient, scale,
// r2d, r2y, r2s) for an omitted variable k times as strong as the benchmark
// (ky = kd), r2yz limited to 1; missing where the benchmark does not allow
// the kd. The vector form of bm_bf1().
real colvector bm_tw_adjk(real matrix M, real scalar k)
{
    real colvector e, s, d, y, z, ok, dz, zx, raw, a

    e = M[., 1]; s = M[., 2]; d = M[., 3]; y = M[., 4]; z = M[., 5]
    ok = (e :< .) :& (s :< .) :& (d :< .) :& (y :< .) :& (z :< .) :&
         (d :>= 0) :& (d :< 1) :& (y :>= 0) :& (y :<= 1) :& (z :>= 0) :& (z :<= 1)
    ok = ok :& ((z :<= 0) :| (k :< (1 :- d) :/ z))
    dz = k*z :/ (1 :- d)
    zx = k*(z :* d) :/ ((1 :- k*z) :* (1 :- d))
    ok = ok :& (dz :< 1) :& (zx :< 1) :& (zx :>= 0)
    raw = ((sqrt(k) :+ sqrt(zx)) :/ sqrt(1 :- zx)):^2 :* (y :/ (1 :- y))
    raw = rowmin((raw, J(rows(raw), 1, 1)))
    a = sign(e) :* (abs(e) - s :* sqrt(raw :* dz :/ (1 :- dz)))
    return(a :/ ok)
}

// Variance of the non-missing elements; missing if there are fewer than 10
real scalar bm_tw_var10(real colvector a)
{
    real colvector b

    b = select(a, a :< .)
    if (rows(b) < 10) return(.)
    return(variance(b))
}

// Robustness value: |adjusted estimate| / SE minus the critical value at
// equal strength r, the SE from the three runs
real scalar bm_tw_hr(real scalar r, real matrix M1, real matrix M2, real matrix M3,
                     real scalar oe, real scalar os, real scalar crit)
{
    real scalar bf, v2, a

    bf = r/sqrt(1 - r)
    v2 = bm_tw_v2(variance(sign(M1[., 1]) :* (abs(M1[., 1]) - M1[., 2]*bf)),
                  variance(sign(M2[., 1]) :* (abs(M2[., 1]) - M2[., 2]*bf)),
                  variance(sign(M3[., 1]) :* (abs(M3[., 1]) - M3[., 2]*bf)))
    a = abs(abs(oe) - os*bf)
    if (v2 >= . | a >= .) return(.)
    if (v2 == 0) return(a == 0 ? . : maxdouble())
    return(a/sqrt(v2) - crit)
}

// Bootstrap robustness value, two-way: the smallest r at which the test
// stops rejecting. A grid of 201 points up to the r at which the adjusted
// estimate of the original fit is zero locates the first crossing, bisection
// refines it. `nused' is the number of replications with a coefficient and a
// scale in the run that has fewest.
real scalar bm_tw_rv(real matrix M1, real matrix M2, real matrix M3, real scalar oe,
                     real scalar os, real scalar crit, real scalar nused)
{
    real matrix B1, B2, B3
    real scalar f2, top, n, i, r, rprev, h, hprev, lo, hi, mid, hm, it

    nused = min((sum((M1[., 1] :< .) :& (M1[., 2] :< .)), sum((M2[., 1] :< .) :& (M2[., 2] :< .)),
                 sum((M3[., 1] :< .) :& (M3[., 2] :< .))))
    B1 = select(M1, (M1[., 1] :< .) :& (M1[., 2] :< .) :& (M1[., 2] :> 0))
    B2 = select(M2, (M2[., 1] :< .) :& (M2[., 2] :< .) :& (M2[., 2] :> 0))
    B3 = select(M3, (M3[., 1] :< .) :& (M3[., 2] :< .) :& (M3[., 2] :> 0))
    if (rows(B1) < 10 | rows(B2) < 10 | rows(B3) < 10 | oe >= . | os >= .) return(.)
    h = bm_tw_hr(0, B1, B2, B3, oe, os, crit)
    if (h >= .) return(.)
    if (h <= 0) return(0)
    f2 = (oe/os)^2
    top = 2*f2/(sqrt(f2^2 + 4*f2) + f2)
    n = 201
    rprev = 0
    hprev = h
    for (i = 2; i <= n; i++) {
        r = (i == n ? top : (i - 1)*(top/(n - 1)))
        h = bm_tw_hr(r, B1, B2, B3, oe, os, crit)
        if (h <= 0) {
            if (hprev >= .) return(.)
            lo = rprev
            hi = r
            for (it = 1; it <= 200; it++) {
                mid = (lo + hi)/2
                if (mid <= lo | mid >= hi) break
                hm = bm_tw_hr(mid, B1, B2, B3, oe, os, crit)
                if (hm >= .) return(.)
                if (hm <= 0) hi = mid
                else lo = mid
            }
            return(hi)
        }
        rprev = r
        hprev = h
    }
    return(.)
}

// Breakdown kd: |adjusted estimate| / SE minus the critical value at kd = k,
// the variances taken over the replications that have a bound at that kd
// (at least 10 in each run, otherwise missing)
real scalar bm_tw_hk(real scalar k, real matrix M1, real matrix M2, real matrix M3,
                     real scalar oe, real scalar os, real scalar od, real scalar oy,
                     real scalar oz, real scalar crit)
{
    real scalar v1, v2, v3, v, bf, dz, yz, a

    v1 = bm_tw_var10(bm_tw_adjk(M1, k))
    v2 = bm_tw_var10(bm_tw_adjk(M2, k))
    v3 = bm_tw_var10(bm_tw_adjk(M3, k))
    if (v1 >= . | v2 >= . | v3 >= .) return(.)
    v = bm_tw_v2(v1, v2, v3)
    bf = bm_bf1(od, oy, oz, k, k, dz, yz)
    if (bf >= . | v >= .) return(.)
    a = abs(abs(oe) - os*bf)
    if (v == 0) return(a == 0 ? . : maxdouble())
    return(a/sqrt(v) - crit)
}

// Breakdown kd, two-way: the first kd at which the test stops rejecting. A
// grid of 401 points up to the kd at which the adjusted estimate of the
// original fit is zero, then bisection. Returns (kd, replications with a
// bound at that kd in the run with fewest, replications with a bound at
// kd = 0 in the run with fewest, code): code 0 found, 2 the estimate of the
// original fit does not reach zero while the benchmark gives a bound, 3 too
// few replications with a bound, or no crossing found.
real rowvector bm_tw_breakdown(real matrix M1, real matrix M2, real matrix M3,
                               real scalar oe, real scalar os, real scalar od,
                               real scalar oy, real scalar oz, real scalar crit,
                               real scalar last)
{
    real scalar nreps, upper, n, i, k, kprev, h, lo, hi, mid, hm, it, kd, nused

    nreps = min((sum(bm_tw_adjk(M1, 0) :< .), sum(bm_tw_adjk(M2, 0) :< .), sum(bm_tw_adjk(M3, 0) :< .)))
    upper = bm_cross1(oe, os, od, oy, oz, last)
    if (upper >= .) return((., ., nreps, 2))
    n = 401
    kprev = 0
    kd = .
    for (i = 1; i <= n; i++) {
        k = (i == n ? upper : (i - 1)*(upper/(n - 1)))
        h = bm_tw_hk(k, M1, M2, M3, oe, os, od, oy, oz, crit)
        if (h >= .) return((., ., nreps, 3))
        if (h <= 0) {
            if (i == 1) kd = 0
            else {
                lo = kprev
                hi = k
                for (it = 1; it <= 200; it++) {
                    mid = (lo + hi)/2
                    if (mid <= lo | mid >= hi) break
                    hm = bm_tw_hk(mid, M1, M2, M3, oe, os, od, oy, oz, crit)
                    if (hm >= .) return((., ., nreps, 3))
                    if (hm <= 0) hi = mid
                    else lo = mid
                }
                kd = hi
            }
            nused = min((sum(bm_tw_adjk(M1, kd) :< .), sum(bm_tw_adjk(M2, kd) :< .),
                         sum(bm_tw_adjk(M3, kd) :< .)))
            return((kd, nused, nreps, 0))
        }
        kprev = k
    }
    return((., ., nreps, 3))
}

// The replications of one run as a matrix (coefficient, scale, r2d, r2y,
// r2s); without a benchmark the last three columns are missing
real matrix bm_tw_get(real scalar d, real scalar dobench, real scalar hassemi)
{
    real colvector dim, E, S, D, Y, Z
    real matrix M

    dim = st_data(., "bm_dim")
    E = st_data(., "est_bs_1")
    S = st_data(., "scale_bs_1")
    if (dobench) {
        D = st_data(., "r2dxj_x_bs_1")
        Y = st_data(., "r2yxj_dx_bs_1")
        Z = (hassemi ? st_data(., "r2dxj_x_semi_bs_1") : D)
    }
    else {
        D = J(rows(E), 1, .)
        Y = D
        Z = D
    }
    M = (E, S, D, Y, Z)
    return(select(M, dim :== d))
}

// Entry point for two cluster variables; the same arguments and the same
// layout of `outname' and `sefixname' as bm_compute(), plus the degrees of
// freedom of the t reference distribution (missing: normal). In `outname'
// 6 and 7 are counts in the run with fewest; code 8 is that of
// bm_tw_breakdown().
void bm_compute2(string scalar snames, real scalar alpha, real scalar dobench,
                 real scalar hassemi, string scalar bfname, string scalar outname,
                 string scalar sefixname, real scalar df)
{
    string rowvector tok
    real scalar oe, os, odof, od, oy, oz, nused, lim, last, code, i, crit, v1, v2, v3, v
    real colvector bf, sefix
    real rowvector out, bd
    real matrix M1, M2, M3

    tok = tokens(snames)
    oe = st_numscalar(tok[1]); os = st_numscalar(tok[2]); odof = st_numscalar(tok[3])
    od = st_numscalar(tok[4]); oy = st_numscalar(tok[5]); oz = st_numscalar(tok[6])
    M1 = bm_tw_get(1, dobench, hassemi)
    M2 = bm_tw_get(2, dobench, hassemi)
    M3 = bm_tw_get(3, dobench, hassemi)
    crit = bm_tw_crit(alpha, df)
    out = J(1, 10, .)

    out[1] = bm_tw_rv(M1, M2, M3, oe, os, crit, nused)
    out[2] = nused

    bf = st_matrix(bfname)
    sefix = J(rows(bf), 1, .)
    for (i = 1; i <= rows(bf); i++) {
        if (bf[i] < .) {
            v1 = bm_tw_var10(sign(M1[., 1]) :* (abs(M1[., 1]) - M1[., 2]*bf[i]))
            v2 = bm_tw_var10(sign(M2[., 1]) :* (abs(M2[., 1]) - M2[., 2]*bf[i]))
            v3 = bm_tw_var10(sign(M3[., 1]) :* (abs(M3[., 1]) - M3[., 2]*bf[i]))
            if (v1 < . & v2 < . & v3 < .) {
                v = bm_tw_v2(v1, v2, v3)
                sefix[i] = sqrt(v)
            }
        }
    }
    st_matrix(sefixname, sefix)

    if (dobench) {
        lim = bm_lim1(od, oy, oz, last)
        out[3] = (oz > 0 ? (1 - od)/oz : .)
        out[4] = bm_capk(od, oy, oz, lim, last)
        bd = bm_tw_breakdown(M1, M2, M3, oe, os, od, oy, oz, crit, last)
        out[5] = bd[1]; out[6] = bd[2]; out[7] = bd[3]; out[8] = bd[4]
        out[9] = bm_bd_conv(oe, os, odof, od, oy, oz, alpha, last, code)
        out[10] = code
    }
    st_matrix(outname, out)
}

// Contour surface with two cluster variables: as bm_contour(), with the
// interval est +/- crit * SE and the p-value of the two-way test at each
// bias factor (R's .strength_curve). A negative V_G + V_H - V_GH is replaced
// by max(V_G, V_H).
void bm_contour2(string scalar snames, string scalar value, real scalar lim,
                 real scalar limy, real scalar grid, real scalar alpha, real scalar df)
{
    string rowvector tok
    real scalar oe, os, nb, bfmax, j, i, col, r, bf, pos, lo, fr, crit, v2, se, d
    real colvector x, y, bfs
    real matrix cv, Z, M
    real rowvector idx, v
    pointer(real matrix) rowvector P

    tok = tokens(snames)
    oe = st_numscalar(tok[1]); os = st_numscalar(tok[2])
    P = J(1, 3, NULL)
    for (d = 1; d <= 3; d++) {
        M = bm_tw_get(d, 0, 0)
        M = select(M, (M[., 1] :< .) :& (M[., 2] :< .))
        if (rows(M) < 10) return
        P[d] = &(M[., (1, 2)])
    }
    crit = bm_tw_crit(alpha, df)

    x = (0::(grid - 1))*(lim/(grid - 1))
    y = (0::(grid - 1))*(limy/(grid - 1))
    bfmax = sqrt(lim/(1 - lim)*limy)
    nb = 400
    bfs = (0::(nb - 1))*(bfmax/(nb - 1))
    cv = J(nb, 4, .)
    v = J(1, 3, .)
    for (j = 1; j <= nb; j++) {
        for (d = 1; d <= 3; d++) {
            v[d] = variance(sign((*P[d])[., 1]) :* (abs((*P[d])[., 1]) - (*P[d])[., 2]*bfs[j]))
        }
        v2 = v[1] + v[2] - v[3]
        if (v2 < . & v2 < 0) v2 = max((v[1], v[2]))
        se = sqrt(v2)
        cv[j, 1] = sign(oe)*(abs(oe) - os*bfs[j])
        cv[j, 2] = cv[j, 1] - crit*se
        cv[j, 3] = cv[j, 1] + crit*se
        cv[j, 4] = bm_tw_pval(cv[j, 1], se, df)
    }
    if (value == "estimate") {
        col = 1
        st_local("ct_which", "estimate")
    }
    else if (value == "pvalue") {
        col = 4
        st_local("ct_which", "pvalue")
    }
    else if (cv[1, 1] < 0) {
        col = 3
        st_local("ct_which", "upper")
    }
    else {
        col = 2
        st_local("ct_which", "lower")
    }

    Z = J(grid*grid, 3, .)
    r = 0
    for (i = 1; i <= grid; i++) {
        for (j = 1; j <= grid; j++) {
            r++
            bf = sqrt(x[i]/(1 - x[i])*y[j])
            pos = (bfmax > 0 ? bf/bfmax*(nb - 1) : 0)
            lo = floor(pos)
            if (lo >= nb - 1) Z[r, 3] = cv[nb, col]
            else {
                fr = pos - lo
                Z[r, 3] = cv[lo + 1, col] + fr*(cv[lo + 2, col] - cv[lo + 1, col])
            }
            Z[r, 1] = x[i]
            Z[r, 2] = y[j]
        }
    }
    st_local("ct_const", strofreal(min(Z[., 3]) == max(Z[., 3])))
    st_dropvar(.)
    idx = st_addvar("double", ("r2dz_x", "r2yz_dx", "z"))
    st_addobs(rows(Z))
    st_store(., idx, Z)
}

end
