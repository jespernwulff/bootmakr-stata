{smcl}
{* *! version 1.2.0.9000  27nov2026}{...}
{viewerjumpto "Syntax" "bootmakr##syntax"}{...}
{viewerjumpto "Description" "bootmakr##description"}{...}
{viewerjumpto "Options" "bootmakr##options"}{...}
{viewerjumpto "Benchmark strength" "bootmakr##strength"}{...}
{viewerjumpto "Breakdown kd and robustness value" "bootmakr##breakdown"}{...}
{viewerjumpto "Standard errors side by side" "bootmakr##secompare"}{...}
{viewerjumpto "Weights" "bootmakr##weights"}{...}
{viewerjumpto "Stored results" "bootmakr##results"}{...}
{viewerjumpto "Examples" "bootmakr##examples"}{...}
{viewerjumpto "Authors" "bootmakr##author"}{...}
{title:Title}

{p2colset 5 20 22 2}{...}
{p2col:{cmd:bootmakr} {hline 2}}Bootstrap inference for sensemakr sensitivity analysis{p_end}
{p2colreset}{...}

{pstd}
This is the development version (1.2.0.9000, branch {cmd:experimental}). The
released command is 1.2.0. What was added since is marked "new" below.


{marker syntax}{...}
{title:Syntax}

{pstd}
Standard mode

{p 8 16 2}
{cmd:bootmakr} {varlist} {ifin} {weight}{cmd:,}
{opth treat(varname)}
[{it:options}]

{pstd}
Program mode

{p 8 16 2}
{cmd:bootmakr} {ifin} {weight}{cmd:,}
{opt treat(string)}
{opt program(string)}
[{it:options}]


{synoptset 30 tabbed}{...}
{synopthdr}
{synoptline}
{syntab:Required}
{synopt:{opth treat(varname)}}treatment variable (standard mode) or label (program mode){p_end}

{syntab:Mode}
{synopt:{opt program(string)}}user-supplied e-class program to bootstrap instead of {cmd:sensemakr}{p_end}

{syntab:Bootstrap}
{synopt:{opt reps(#)}}number of bootstrap replications; default is {cmd:reps(1000)}{p_end}
{synopt:{opt seed(#)}}random-number seed{p_end}
{synopt:{opth cluster(varlist)}}variable identifying resampling clusters; two variables for two-way clustering{p_end}
{synopt:{opt twowaycrit(normal|t)}}new: reference distribution of the two-way test; default is {cmd:twowaycrit(normal)}{p_end}
{synopt:{opth idcluster(varname)}}variable for new cluster IDs in bootstrap samples{p_end}
{synopt:{opth strata(varname)}}variable identifying strata{p_end}
{synopt:{opt dots(#)}}display a dot every {it:#} replications; {cmd:0} = no dots{p_end}
{synopt:{opt saving(filename)}}save bootstrap replications to {it:filename}{p_end}
{synopt:{opt verbose}}display default {cmd:bootstrap} header and table{p_end}

{syntab:Sensitivity (standard mode)}
{synopt:{opth benchmark(varlist)}}benchmark covariate(s) for bound calculation{p_end}
{synopt:{opth gbenchmark(varlist)}}group benchmark covariate(s){p_end}
{synopt:{opt kd(numlist)}}multiplier(s) for benchmark strength on treatment; default is {cmd:kd(1)}; accepts multiple values{p_end}
{synopt:{opt ky(numlist)}}multiplier(s) for benchmark strength on outcome; defaults to {cmd:kd}{p_end}
{synopt:{opt q(#)}}percentage of treatment effect to explain; default is {cmd:q(1)}{p_end}
{synopt:{opt suppress}}suppress {cmd:sensemakr} output{p_end}
{synopt:{opt boundsindex(# #)}}row and column indices for {cmd:e(bounds)}; default is {cmd:1 5}{p_end}
{synopt:{opt fixbenchmark}}new: hold the benchmark's strength at its value in the original data{p_end}

{syntab:Weights (standard mode; new)}
{synopt:{opth semiweights(varlist)}}semi-weights for the benchmark: the weights formed without it{p_end}
{synopt:{opt wprogram(command)}}program that re-estimates the weights on every resample{p_end}

{syntab:Passed on to sensemakr unchanged; see {help bootmakr##passthrough:remark}}
{synopt:{opt kr(numlist)}}relative strength parameter(s); values in (0, 1]{p_end}
{synopt:{opth r2dxj_x(numlist)}}partial R-squared of confounder with treatment{p_end}
{synopt:{opth r2yxj_dx(numlist)}}partial R-squared of confounder with outcome{p_end}
{synopt:{opt bound_label(string)}}custom label for the bounds{p_end}
{synopt:{opt reduce}}use reduce formula for bound{p_end}

{syntab:Significance}
{synopt:{opt alpha(#)}}significance level; default is {cmd:alpha(0.05)}{p_end}
{synopt:{opt level(#)}}confidence level; default is {cmd:level(95)}{p_end}

{syntab:Display}
{synopt:{opt plot}}plot estimates and CIs across {cmd:kd} values (requires multiple {cmd:kd}){p_end}
{synopt:{opt contour(spec)}}new: contour plot over the two partial R-squared of the omitted variable{p_end}

{syntab:Convergence}
{synopt:{opt converge(string)}}run convergence diagnostics with suboptions{p_end}
{synoptline}
{p2colreset}{...}

{pstd}
In standard mode {cmd:aweight}s and {cmd:pweight}s are allowed (new); see
{help bootmakr##weights:Weights}. {cmd:fweight}s and {cmd:iweight}s are not.
In program mode weights are not allowed: your program applies them.


{marker description}{...}
{title:Description}

{pstd}
{cmd:bootmakr} performs bootstrap inference for {cmd:sensemakr} sensitivity
analysis. It wraps Stata's {cmd:bootstrap} command around {cmd:sensemakr} to
produce percentile bootstrap confidence intervals, bootstrap p-values, and
bootstrap standard errors for bias-adjusted treatment effects.

{pstd}
In {bf:standard mode}, you supply a {varlist} (dependent variable and
controls) and {opt treat()} specifying the treatment variable. {cmd:bootmakr}
constructs and bootstraps the {cmd:sensemakr} call internally.

{pstd}
In {bf:program mode}, you supply a user-written e-class program via
{opt program()} that itself calls {cmd:sensemakr} (or any command that stores
results in {cmd:e(bounds)}). {opt treat()} is used only as a display label.
This mode is useful when you need to control the estimation before
{cmd:sensemakr}, e.g., running a specific regression first.

{pstd}
The bootstrap replaces the analytic confidence interval of {cmd:sensemakr},
which rests on the conventional OLS variance formula, and with it the
impact threshold of a confounding variable (ITCV), whose reading as a
product of correlations breaks down when the regression calls for
heteroskedasticity- or cluster-robust standard errors (Lonati and Wulff
2026). The procedure follows Cinelli, Ferwerda, and Hazlett (2024, Appendix
C): resample the data as you would choose standard errors (observations,
or whole clusters with {opt cluster()}), rerun {cmd:sensemakr} and keep the
bias-adjusted estimate in every replication.

{pstd}
When multiple {cmd:kd} values are specified, {cmd:bootmakr} bootstraps each
bound separately and reports results for each; the p-value of each {cmd:kd}
uses that {cmd:kd}'s own number of successful replications as denominator.
The {opt plot} option produces a coefficient plot across {cmd:kd} values.

{pstd}
Below the bootstrap table {cmd:bootmakr} reports, in standard mode,

{phang2}
how strong the benchmark is, and therefore how strong the hypothetical
omitted variable is assumed to be, including its impact on the scale of the
ITCV; see {help bootmakr##strength:Benchmark strength};

{phang2}
new: the breakdown kd, the smallest {cmd:kd} at which the estimate stops
being significant, and the robustness value; see
{help bootmakr##breakdown:Breakdown kd and robustness value};

{phang2}
new: the standard errors of the adjusted estimate side by side, and the
ratio of the robust to the conventional standard error; see
{help bootmakr##secompare:Standard errors side by side}.

{pstd}
The table itself is unchanged from version 1.2.0: for a given seed, a call
that uses none of the new options returns the numbers that 1.2.0 returns.
There are two exceptions. The row of {opt boundsindex()}, which 1.2.0
ignored, is honoured. And where the implied partial R-squared of the omitted
variable with the outcome exceeds 1, it is now set to 1 and the calculation
goes on, as in the R package; 1.2.0 stopped there when it happened in the
data and left the replication out when it happened in a resample (see
{help bootmakr##breakdown:Breakdown kd and robustness value}).

{pstd}
A getting-started guide, a step-by-step replication of a published study and
the argument behind the command are at
{browse "https://jespernwulff.github.io/bootmakr/"}.


{marker options}{...}
{title:Options}

{dlgtab:Required}

{phang}
{opth treat(varname)} specifies the treatment variable in standard mode.
In program mode, {opt treat(string)} is a label used in the output table.

{dlgtab:Mode}

{phang}
{opt program(string)} specifies a user-written program that posts
results to {cmd:e(bounds)}. When this option is specified, {cmd:bootmakr}
enters program mode and does not accept a {varlist}. Sensitivity options
({cmd:benchmark}, {cmd:kd}, etc.) are not passed by {cmd:bootmakr} in this
mode; your program is responsible for including them. The blocks and options
marked "new" are not available in program mode.

{dlgtab:Bootstrap}

{phang}
{opt reps(#)} specifies the number of bootstrap replications. The default
is 1000.

{phang}
{opt seed(#)} sets the random-number seed for reproducibility.

{phang}
{opth cluster(varlist)} specifies a variable identifying clusters for
cluster bootstrap resampling. New: with two variables, for example
{cmd:cluster(firm year)}, the two-way cluster bootstrap of the R package is
used; see {help bootmakr##twoway:Two-way clustering}. More than two
variables are not allowed.

{phang}
{opt twowaycrit(normal|t)} (new) chooses the reference distribution of the
test with two cluster variables. The default {cmd:normal} uses the normal
distribution for the interval, the p-value, the robustness value and the
breakdown kd. {cmd:t} uses a t distribution with min(G, H) - 1 degrees of
freedom, G and H being the numbers of clusters of the two variables; it
needs at least two clusters in each. With one cluster variable or none the
option is ignored.

{phang}
{opth idcluster(varname)} creates a new variable containing unique
cluster identifiers in the bootstrap samples. Not available with two cluster
variables.

{phang}
{opth strata(varname)} specifies a variable identifying strata for
stratified bootstrap resampling. Not available with two cluster variables.

{phang}
{opt dots(#)} requests that a dot be displayed every {it:#} replications
to show progress. The default is {cmd:0} (no dots).

{phang}
{opt saving(filename)} saves the bootstrap replications to {it:filename}.
The adjusted estimates are in {cmd:bound1_bs_1}, {cmd:bound2_bs_1}, ..., one
variable per {cmd:kd}. New: in standard mode the file is stored in double
precision and also holds, for every replication, the unadjusted coefficient
of the treatment ({cmd:est_bs_1}), its scale, the standard error times the
square root of the residual degrees of freedom ({cmd:scale_bs_1}), and the
partial R-squared of the benchmark with the treatment
({cmd:r2dxj_x_bs_1}; with semi-weights also {cmd:r2dxj_x_semi_bs_1}) and
with the outcome ({cmd:r2yxj_dx_bs_1}). The adjusted estimate for any
strength of the omitted variable can be computed from these columns. The
table is computed from the adjusted estimates rounded to single precision,
as in 1.2.0, so that its numbers are unchanged. {it:filename} must not
contain spaces.

{phang}
{opt verbose} displays the default {cmd:bootstrap} header and coefficient
table. By default, {cmd:bootmakr} suppresses the standard {cmd:bootstrap}
output and displays its own formatted table.

{dlgtab:Sensitivity (standard mode)}

{phang}
{opth benchmark(varlist)} specifies one or more benchmark covariates
for calculating sensitivity bounds. With several variables and one {cmd:kd}
the table refers to the first unless {opt boundsindex()} names another row;
with several {cmd:kd} it refers to the first.

{phang}
{opth gbenchmark(varlist)} specifies one or more group benchmark
covariates.

{phang}
{opt kd(numlist)} specifies one or more multipliers for benchmark
strength on treatment: the omitted variable is assumed {it:kd} times as
strong as the benchmark. The default is {cmd:kd(1)}, an omitted variable
exactly as strong as the benchmark. When multiple values are given (e.g.,
{cmd:kd(1 2 3)}), {cmd:bootmakr} bootstraps each bound separately.

{phang}
{opt ky(numlist)} specifies multipliers for benchmark strength on
outcome. If omitted, defaults to the value(s) of {cmd:kd}.

{phang}
{opt kr(numlist)} specifies relative strength parameter(s); values
must be in (0, 1].

{phang}
{opt q(#)} specifies the fraction of the treatment effect to be explained
by the confounder. The default is {cmd:q(1)}.

{phang}
{opth r2dxj_x(numlist)} specifies the hypothesized partial R-squared of
the confounder with the treatment.

{phang}
{opth r2yxj_dx(numlist)} specifies the hypothesized partial R-squared of
the confounder with the outcome.

{phang}
{opt bound_label(string)} specifies a custom label for the bounds in
{cmd:sensemakr} output.

{phang}
{opt reduce} uses the reduce formula for bound calculation.

{phang}
{opt suppress} suppresses {cmd:sensemakr} output during each replication.

{phang}
{opt boundsindex(# #)} specifies the row and column indices used to
extract the bound from {cmd:e(bounds)}. The default is {cmd:1 5}; column 5
is the adjusted estimate. {cmd:e(bounds)} has one row per benchmark and
{cmd:kd}: the {opt benchmark()} variables in the order given, then the
{opt gbenchmark()} group. Changed: with a single {cmd:kd} the row is now
honoured, so that {cmd:boundsindex(2 5)} with {cmd:benchmark(a b)} reports
the estimate for benchmark {cmd:b}, and the blocks below the table describe
that benchmark. Version 1.2.0 read the row and did not use it: it reported
row 1 whatever the option said. With several {cmd:kd} the first rows are
used, one per {cmd:kd}, as before. The blocks marked "new" need column 5.

{phang}
{opt fixbenchmark} (new) takes the partial R-squared of the benchmark with
the treatment and with the outcome from the original data in every
replication instead of re-estimating them there, so that the omitted
variable has the same strength throughout. The table and the breakdown kd
then refer to that fixed strength. This is the bootstrap of Wainstein and
Hazlett (2026), who hold the two partial R-squared of the omitted variable
fixed. It leaves out the uncertainty about how strong the benchmark is. In
these replications the adjusted estimate is computed in closed form from the
coefficient and its scale; {cmd:sensemakr} is run on the original data only.

{marker passthrough}{...}
{pstd}
{bf:Remark.} {opt kr()}, {opt r2dxj_x()}, {opt r2yxj_dx()},
{opt bound_label()} and {opt reduce} are passed on to {cmd:sensemakr}
unchanged and therefore require a version of {cmd:sensemakr} that accepts
them. The version distributed by SSC at the time of writing (distribution
date 28 April 2020) does not: with it these five options stop with error
r(198). Every other option documented here works with that version. A
benchmark is required in standard mode: specify {opt benchmark()} or
{opt gbenchmark()}.

{dlgtab:Weights (standard mode)}

{phang}
{opth semiweights(varlist)} (new) gives the semi-weights of the benchmark
(Wainstein and Hazlett 2026): weights formed in the same way as the weights
but without the benchmark covariate. Give one variable per {opt benchmark()}
variable, in the same order, each formed without that covariate;
{opt gbenchmark()} takes one, formed without the whole group. Requires
weights. See {help bootmakr##weights:Weights}.

{phang}
{opt wprogram(command)} (new) names a program, with its arguments if it
has any, that fills the weight variable, and the {opt semiweights()}
variables if there are any, from the data in memory. {cmd:bootmakr} runs it
once on the data and then on every resample, so that the weights are
re-estimated within replications (Option 1 of Wainstein and Hazlett 2026).
The weight must then be given as a variable, {cmd:[pweight = }{it:varname}{cmd:]},
and the variable must exist. A resample on which the program stops with an
error counts as a failed replication. See {help bootmakr##weights:Weights}.

{dlgtab:Significance}

{phang}
{opt alpha(#)} specifies the significance level. The default is 0.05.
This option is mutually exclusive with {opt level()}.

{phang}
{opt level(#)} specifies the confidence level as a percentage (e.g., 95).
This option is mutually exclusive with {opt alpha()}.

{dlgtab:Display}

{phang}
{opt plot} produces a coefficient plot showing the point estimates and
bootstrap confidence intervals across {cmd:kd} values. Requires that
multiple {cmd:kd} values are specified. Solid markers indicate
p < alpha; hollow markers indicate p >= alpha.

{phang}
{opt contour(spec)} (new) draws contours, over the partial R-squared of the
omitted variable with the treatment (horizontal axis) and with the outcome
(vertical axis), of a quantity computed from the stored replications with
that strength held fixed across replications. {it:spec} starts with what is
drawn:

{phang2}
{cmd:ci}, the limit of the percentile bootstrap interval that lies nearer
zero;

{phang2}
{cmd:estimate}, the adjusted estimate;

{phang2}
{cmd:pvalue}, the bootstrap p-value.

{pmore}
The dashed line marks where the bootstrap test stops rejecting; on the
diagonal it passes through the bootstrap robustness value. The rows of the
table are marked. When the benchmark is re-estimated in every replication,
which is the default, the interval in the table differs from the one drawn
at its point; with {opt fixbenchmark} they agree. The graph is named
{cmd:bootmakr_contour}. Standard mode only.

{pmore}
Suboptions, after the keyword and separated by spaces:

{phang2}
{opt lim(#)} and {opt limy(#)} set the upper ends of the two axes. The
defaults are 0.4, or 1.2 times the largest value in the table if that is
larger (at most 0.99 and 1).

{phang2}
{opt grid(#)} sets the number of grid points per axis; the default is 100.

{phang2}
{opt levels(#)} sets the number of contour levels; the default is 10.

{phang2}
{opt savedata(filename)} saves the surface ({cmd:r2dz_x}, {cmd:r2yz_dx},
{cmd:z}) to {it:filename}.

{dlgtab:Convergence}

{phang}
{opt converge(string)} runs convergence diagnostics to assess whether the
number of bootstrap replications is sufficient. Produces three combined
graphs: a histogram of the bootstrap distribution, and plots of the
standard error and p-value as functions of the number of replications.
Also displays a summary table with coefficient of variation statistics.

{pmore}
Suboptions of {opt converge()}:

{phang2}
{opt minreps(#)} specifies the minimum number of replications to start
the convergence assessment. The default is 500.

{phang2}
{opt stepsize(#)} specifies the increment between evaluation points.
The default is 500.

{phang2}
{opt threshold(#)} specifies the replication count above which "high"
convergence statistics are reported. The default is 75% of {cmd:reps()}.

{phang2}
{opt savedata(filename)} saves the convergence data to {it:filename}.


{marker strength}{...}
{title:Benchmark strength}

{pstd}
The bootstrap table is followed by a descriptive block with two parts.

{phang2}
{bf:Observed strength of the benchmark}: the partial R-squared of the
benchmark with the treatment given the other covariates, and with the
outcome given the treatment and the covariates, together with their square
roots (absolute partial correlations). The benchmark is the one the table
refers to: the {opt benchmark()} variable of the row reported, or the
{opt gbenchmark()} group, for which the group partial R-squared is given.
(Version 1.2.0 described the group whenever {opt gbenchmark()} was
specified, also when {opt benchmark()} was specified with it and the table
therefore reported its first variable.) With {opt semiweights()} a third
line gives the partial R-squared with the treatment under the semi-weights.

{phang2}
{bf:Implied strength of the omitted variable} at each {cmd:kd}:
{cmd:sensemakr}'s bounds on the same two partial R-squared values, which the
adjusted estimates are based on, and the {bf:impact} of the omitted
variable: the product of its partial correlations with the outcome and with
the treatment, both given the covariates only. This is the scale on which
the impact threshold of a confounding variable (ITCV) is stated, so that a
reader used to the ITCV can judge how strong the assumed omitted variable
is. {cmd:sensemakr}'s outcome bound conditions on the treatment as well; the
correlation given the covariates only is recovered with the recursion
formula for partial correlations, r_yz.x = r_yz.dx * sqrt((1 - r_yd.x^2)(1 -
r_dz.x^2)) + r_yd.x * r_dz.x, where r_yd.x is the partial correlation of
outcome and treatment given the covariates ({cmd:sensemakr}'s
{cmd:e(r2yd_x)}, signed). The bounds identify magnitudes only, so the signs
are set to the case the adjustment removes: the omitted variable biases the
estimate away from zero (towards zero with {opt reduce}).

{pstd}
Both parts are functions of the data alone. No standard error enters them,
so they do not depend on the variance estimator and are not bootstrapped.
None of them is a threshold, and no t-implied correlation is reported: the
impact is comparable with the strength of an observed variable, not with an
ITCV computed from robust standard errors. In program mode only the implied
part is available, and only if the user program leaves {cmd:sensemakr}'s
{cmd:e()} results behind.


{marker breakdown}{...}
{title:Breakdown kd and robustness value (new)}

{pstd}
Both are computed without refitting, from four numbers stored for every
replication: the unadjusted coefficient, its scale, and the benchmark's two
partial R-squared. The bias-adjusted estimate is sign(b) * (|b| - scale *
bf), where the bias factor bf = sqrt(R2yz.dx * R2dz.x / (1 - R2dz.x)) is a
closed form in {cmd:kd} and the benchmark's partial R-squared, so the
adjusted estimate of every replication can be evaluated at any {cmd:kd} and
at any strength. They are reported in standard mode, for the adjusted
estimate (column 5 of {opt boundsindex()}) and without {opt reduce}.

{pstd}
The {bf:breakdown kd} is the smallest {cmd:kd}, with {cmd:ky} = {cmd:kd},
at which the estimate is no longer significant at {cmd:alpha}, for the
benchmark the table refers to. Two numbers are given.

{phang2}
The first is judged by the confidence interval that {cmd:sensemakr}
reports, which rests on the conventional OLS standard error: running
{cmd:sensemakr} with a {cmd:kd} marginally below that value gives an
interval that excludes zero, marginally above it one that includes zero.
Where the implied R2yz.dx has been set to 1 the conventional standard error
is zero, and the value reported is then the {cmd:kd} at which the adjusted
estimate itself reaches zero.

{phang2}
The second is judged by the bootstrap test of the table: running
{cmd:bootmakr} with the same {opt seed()} and a {cmd:kd} marginally below
that value returns a p-value below {cmd:alpha}, and marginally above it a
p-value of at least {cmd:alpha}. It does not depend on the {cmd:kd} of the
call.

{pstd}
A benchmark allows only so large a {cmd:kd}. The bound stops existing where
the implied partial R-squared of the omitted variable with the treatment
reaches 1, at {cmd:kd} = (1 - R2dxj.x) / R2dxj.x; this is the "largest kd
this benchmark allows". The limit differs between replications, and a
replication beyond its own limit has no adjusted estimate and is left out,
as it is in the table; a note says how many are left out at the reported
value. A benchmark that is strongly related to the treatment has a low
limit, and close to the limit the bias grows without bound, so a breakdown
kd near the limit reflects the limit more than the estimate.

{pstd}
The implied partial R-squared with the outcome can exceed 1 at a smaller
{cmd:kd}. It is then set to 1: the omitted variable is taken to explain all
that is left of the outcome, which is the most that an omitted variable of
that strength with the treatment can do. This is what {cmd:sensemakr} for R
and the R package do. {cmd:sensemakr} for Stata stops at that point with an
error, and {cmd:bootmakr} up to 1.2.0 stopped with it, or left the
replication out when it happened in a resample. Leaving those replications
out removes the ones in which the benchmark is strongest, so the rule of the
R package is used in the data and in every replication. A note says so when
it applies to the data, {cmd:r(n_capped)} counts the {cmd:kd} of the call
concerned, and {cmd:r(kd_max)} is the {cmd:kd} from which it applies. The
conventional standard error of the adjusted estimate is zero there.
{cmd:sensemakr} still stops when a column of {opt boundsindex()} other than
5 is asked for, and in program mode the user's program decides.

{pstd}
The {bf:robustness value} of the treatment coefficient needs no benchmark:
it is the strength an omitted variable must have, as a partial R-squared
with the treatment and with the outcome alike, to overturn the result.
Three numbers are given. The first two are {cmd:sensemakr}'s: the strength
that brings the adjusted estimate to zero, and the strength at which it is
no longer significant at {cmd:alpha} when judged with the conventional OLS
standard error (shown as 0 when the estimate is not significant to begin
with, where {cmd:sensemakr} for Stata leaves it missing). The third is the bootstrap counterpart of the second: the
smallest strength at which the bootstrap p-value of the adjusted estimate,
with that strength held fixed across replications, is at least
{cmd:alpha}. It uses every replication in which the regression could be
fitted and is available for {cmd:q(1)}. It carries the same notion of
uncertainty as the table: the sampling variability of the adjusted estimate
for an omitted variable of given strength. It is not a statement about the
robust standard error that the regression including the omitted variable
would have had.

{pstd}
As in the table, the omitted variable is taken to pull the coefficient of
each replication towards zero, whatever its sign in that replication (this
is {cmd:sensemakr}'s rule). When many replications have a coefficient of
the opposite sign to the estimate, as with a weak effect, this convention
raises both bootstrap values, and a bootstrap value above the conventional
one should then not be read as greater robustness.

{pstd}
Both bootstrap values are set by the tail of the bootstrap distribution:
with {cmd:alpha(0.05)}, by the 2.5 percent of replications closest to zero.
They therefore need more replications than a standard error does. Use 1,000
or more, and expect them still to differ by a few percent from one seed to
the next.

{pstd}
{bf:The R package.} The Stata command and the R package compute these
numbers in the same way: applied to the same replications they return the
same robustness value and the same breakdown kd. The conventional breakdown
kd uses a t critical value with one degree of freedom fewer than the fit in
both, as the interval of {cmd:sensemakr} for Stata does; the interval that
{cmd:sensemakr} for R prints takes the degrees of freedom of the fit and
reaches zero at a {cmd:kd} that differs in the sixth or seventh digit. One
difference remains with one cluster variable or none: the percentile of the
bootstrap interval is Stata's in Stata and R's default in R, so the two
programs give slightly different limits for the same replications. Two-way
clustering is available in both; what differs there is listed under
{help bootmakr##twoway:Two-way clustering}.


{marker twoway}{...}
{title:Two-way clustering (new)}

{pstd}
With two variables in {opt cluster()} the standard errors allow for
dependence within the clusters of each. The procedure is the two-way cluster
bootstrap of the R package, built on the variance combination of Cameron,
Gelbach, and Miller (2011). Three bootstrap runs of {opt reps()}
replications each are made: one resampling the clusters of the first
variable (G), one those of the second (H), and one those of their
intersection (GH), the groups of observations that share both values. Each
run gives a variance of the adjusted estimate, and the three are combined:

{p 8 8 2}
V = V_G + V_H - V_GH,  SE = sqrt(V).

{pstd}
The interval is the estimate plus and minus a critical value times SE, and
the p-value is that of the ratio of estimate to SE, both from the normal
distribution or, with {cmd:twowaycrit(t)}, from a t distribution with
min(G, H) - 1 degrees of freedom. The table is headed "Normal-approx" or
"t-approx" where it says "Percentile" with one cluster variable. A variance
is computed only from a run with at least 10 replications that have an
adjusted estimate.

{pstd}
{bf:A negative variance.} V can be negative in small samples. It is then
replaced by the larger of V_G and V_H, which is conservative, a warning is
shown, and {cmd:r(var_neg_fix)} is 1.

{pstd}
{bf:Robustness value and breakdown kd.} Both are the smallest strength, or
the smallest {cmd:kd}, at which the two-way test stops rejecting, with the
three variances recomputed at every strength from the stored replications. A
grid locates the first crossing (201 points for the robustness value, 401
for the breakdown kd) and bisection refines it. The counts
{cmd:r(rv_n_used)}, {cmd:r(kd_n_used)} and {cmd:r(kd_n_reps)} refer to the
run that has fewest. The "benchmark fixed" standard error, {cmd:fixbenchmark},
{cmd:contour()} and {cmd:converge()} use the same combination of three
variances; the histogram of {cmd:converge()} shows the intersection run.

{pstd}
{bf:Closed form.} In the comparison of standard errors the closed form is
the two-way CR1 standard error: the CR1 variance with the first cluster
variable plus that with the second minus that with the intersection, each
with Stata's correction. If this is not positive the closed form is left
empty and the ratio of robust to conventional is not shown. Wainstein and
Hazlett (2026) give the closed form for one cluster variable; its use with
two is an extension made here, as in the R package.

{pstd}
{bf:The seed.} {opt seed()} is set once, before the first run. The three
runs then follow one another without the seed being set again, in the order
first variable, second variable, intersection, so a call with a given seed
is reproducible. The first run is the run a call with the first variable
alone in {opt cluster()} and the same seed would make.

{pstd}
{bf:The sample.} An observation with a missing value in either cluster
variable is left out of the regression and of all three runs.

{pstd}
{bf:Saved replications.} {opt saving()} writes one file with the three runs
below one another, in double precision: {cmd:bm_dim} is 1, 2 or 3 for the
run (first variable, second variable, intersection) and {cmd:bm_rep} numbers
the replications within the run. The other variables are those described
under {opt saving()}.

{pstd}
{bf:What is available.} Weights, {opt semiweights()}, {opt wprogram()},
{opt fixbenchmark}, {opt contour()}, {opt converge()}, {opt plot}, several
{cmd:kd} and both kinds of benchmark work with two cluster variables. Not
available, and refused with an error: {opt strata()}, {opt idcluster()},
{opt program()}, and a column of {opt boundsindex()} other than 5. A few
clusters in a dimension give a warning below 10.

{pstd}
{bf:Differences from the R package.} The method is the same, and R's
functions applied to the replications saved by Stata return the table, the
robustness value and the breakdown kd of Stata. Six points differ. (1) The
random numbers are Stata's, so the same seed does not give R's replications.
(2) An observation with a missing value in a cluster variable is left out
altogether; R keeps it in the regression and only never draws it in the run
of that variable. (3) Where R refines a crossing with its root finder, Stata
uses bisection; the results agree to many digits. (4) The table with two
cluster variables is computed from the replications in double precision,
while the table with one cluster variable or none rests on replications
rounded to single precision, as in version 1.2.0. (5) A cluster variable
with a single cluster is refused, because Stata's {cmd:bootstrap} cannot
resample one cluster; R stops in that case only with the t reference
distribution. (6) {opt idcluster()} and {opt program()} exist in Stata only
and are not available with two cluster variables.


{marker secompare}{...}
{title:Standard errors side by side (new)}

{pstd}
After the robustness values the standard errors of the adjusted estimate
are set side by side, one row per {cmd:kd}.

{phang2}
{bf:Bootstrap}: the standard error of the table.

{phang2}
{bf:Benchmark fixed}: the bootstrap standard error with the strength of the
omitted variable held at its value in the original data, computed from the
same replications. The difference between the two is the part of the
uncertainty that comes from estimating the benchmark. Not shown with
{opt fixbenchmark}, where the table itself is this number.

{phang2}
{bf:Conventional}: {cmd:sensemakr}'s adjusted standard error, which rests
on the conventional OLS standard error.

{phang2}
{bf:Closed form}: the closed form of Wainstein and Hazlett (2026): the
robust standard error of the original fit multiplied by sqrt((1 - R2yz.dx)
/ (1 - R2dz.x)), with one more regressor in its finite-sample correction.
The robust standard error is HC1 without {opt cluster()}, CR1 with one
cluster variable and two-way CR1 with two (see
{help bootmakr##twoway:Two-way clustering}); strata are ignored. These are Stata's {cmd:vce(robust)} and
{cmd:vce(cluster)}: the variance is multiplied by n / (n - k) for HC1 and by
G / (G - 1) * (n - 1) / (n - k) for CR1, with n the number of observations
with a positive weight, G the number of clusters and k the number of
regressors, which for the adjusted standard error includes the omitted
variable (equation 58 of Wainstein and Hazlett 2026).

{pstd}
The closed form assumes that the omitted variable shrinks every residual of
the outcome and of the treatment by the same proportion, and Acedanski
(2026) shows that an omitted variable can move a robust standard error by
much more than that. The last two standard errors refer to the regression
that would include the omitted variable. The bootstrap refers to the
sampling variability of the adjusted estimate, so the columns answer
different questions and need not agree.

{pstd}
The output ends with the
{bf:ratio of the robust to the conventional standard error}
of the treatment coefficient in the unadjusted regression,
and with the change in that ratio when each benchmark covariate (the
{opt gbenchmark()} group as one block) is taken out of the regression and
put back (Acedanski 2026, Section 6.2). A ratio away from one means that
robust and conventional inference already differ before any omitted
variable is considered. The change is a yardstick for how far one more
covariate might move the ratio. {cmd:r(se_ratio_cap)} is the ratio plus the
largest positive change.


{marker weights}{...}
{title:Weights (new)}

{pstd}
{cmd:sensemakr} for Stata does not accept weights, and neither does the
{cmd:bootstrap} prefix for the command it runs. With weights {cmd:bootmakr}
therefore computes the bound of Cinelli and Hazlett (2020) and the adjusted
estimate itself, in closed form, and {cmd:sensemakr} is not called. The
weights enter the outcome model and the treatment model that measures the
benchmark's strength, so every partial R-squared is a weighted one.
{cmd:aweight}s and {cmd:pweight}s give the same results; {opt kr()},
{opt r2dxj_x()}, {opt r2yxj_dx()}, {opt bound_label()}, {opt reduce} and
{opt q()} are not available, and {opt benchmark()} and {opt gbenchmark()}
cannot be combined. With unit weights the results are those of the
unweighted run.

{pstd}
{bf:Weights as a variable.} Each unit is resampled together with its
weight; the weights are not re-estimated within replications. Units with a
weight of zero stay in the data that are resampled and do not enter the
regressions; the number of observations reported is the number with a
positive weight.

{pstd}
{bf:Weights re-estimated in every replication.} Weights that are estimated
from the data, such as inverse propensity score weights, are themselves
uncertain. With {opt wprogram()} a program of yours fills the weight
variable from the data in memory, and {cmd:bootmakr} runs it on every
resample. For example,

{phang2}{cmd:. program define myipw}{p_end}
{phang2}{cmd:      tempvar p}{p_end}
{phang2}{cmd:      quietly logit d x1 x2}{p_end}
{phang2}{cmd:      quietly predict double `p'}{p_end}
{phang2}{cmd:      quietly replace w = cond(d == 1, 1/`p', 1/(1 - `p'))}{p_end}
{phang2}{cmd:  end}{p_end}
{phang2}{cmd:. generate double w = .}{p_end}
{phang2}{cmd:. bootmakr y d x1 x2 [pweight = w], treat(d) benchmark(x1) wprogram(myipw) semiweights(sw)}{p_end}

{pstd}
(with a second logit in the program that fills {cmd:sw}; see the next
paragraph). After the command the weight variable holds the weights the
program estimated on the data.

{pstd}
{bf:Semi-weights.} Weights that balance a covariate between treated and
control units remove its association with the treatment. Its weighted
partial R-squared with the treatment is then close to zero and says little
about how strongly a variable like it can confound, and a bound built on it
understates the bias. Semi-weights (Wainstein and Hazlett 2026) are the
weights formed in the same way but without the benchmark covariate. With
{opt semiweights()} the benchmark's partial R-squared with the treatment is
measured twice, with the weights (R2w) and with the semi-weights (R2s), and
the bound on the omitted variable is that of Wainstein and Hazlett (their
equations 25 and 26), which starts from R2dz.x = kd * R2s / (1 - R2w). The
largest kd the benchmark allows becomes (1 - R2w) / R2s. {cmd:kd} then
compares the omitted variable under the weights with the benchmark under
the semi-weights. This is their definition and not that of Cinelli and
Hazlett (2020); the two coincide, and the bound is {cmd:sensemakr}'s, when
the semi-weights equal the weights. The outcome side is measured with the
weights throughout. Without {opt wprogram()} the semi-weights are resampled
with their units; with it, the program must fill them as well.

{pstd}
{opt wprogram()} together with a benchmark and no {opt semiweights()} gives
a warning, because estimated weights usually depend on the covariates. If
yours do not depend on the benchmark, give the weight variable in
{opt semiweights()} too: the results are the same and the warning is not
shown. Weights given as a variable without {opt wprogram()} give no
warning, because survey weights cannot be told apart from estimated ones.


{marker results}{...}
{title:Stored results}

{pstd}
{cmd:bootmakr} stores the following in {cmd:r()}:

{synoptset 25 tabbed}{...}
{p2col 5 25 29 2: Scalars}{p_end}
{synopt:{cmd:r(N)}}number of observations (with weights: those with a positive weight){p_end}
{synopt:{cmd:r(N_reps)}}number of bootstrap replications{p_end}
{synopt:{cmd:r(N_successful)}}number of replications in which every bound was computed{p_end}
{synopt:{cmd:r(N_clust)}}number of clusters (if {cmd:cluster()} specified with one variable){p_end}
{synopt:{cmd:r(N_clust1)}, {cmd:r(N_clust2)}, {cmd:r(N_clust12)}}new, two cluster variables: clusters of the first, of the second, of the intersection{p_end}
{synopt:{cmd:r(N_fail)}}new, two cluster variables: failed replications, summed over the three runs{p_end}
{synopt:{cmd:r(var_neg_fix)}}new, two cluster variables: 1 if V_G + V_H - V_GH was negative for a row and replaced{p_end}
{synopt:{cmd:r(crit_df)}}new, {cmd:twowaycrit(t)}: degrees of freedom, min(G, H) - 1{p_end}
{synopt:{cmd:r(estimate)}}point estimate (first {cmd:kd} value){p_end}
{synopt:{cmd:r(se)}}bootstrap standard error{p_end}
{synopt:{cmd:r(ci_lower)}}lower bound of percentile CI{p_end}
{synopt:{cmd:r(ci_upper)}}upper bound of percentile CI{p_end}
{synopt:{cmd:r(p)}}bootstrap p-value (two-sided){p_end}
{synopt:{cmd:r(r2dxj_x)}}partial R-squared of the benchmark with the treatment{p_end}
{synopt:{cmd:r(r2yxj_dx)}}partial R-squared of the benchmark with the outcome{p_end}
{synopt:{cmd:r(r2dz_x)}}implied partial R-squared of the omitted variable with the treatment (first {cmd:kd} value){p_end}
{synopt:{cmd:r(r2yz_dx)}}implied partial R-squared of the omitted variable with the outcome (first {cmd:kd} value){p_end}
{synopt:{cmd:r(impact)}}impact of the omitted variable on the scale of the ITCV (first {cmd:kd} value){p_end}
{synopt:{cmd:r(r_yd_x)}}partial correlation of the outcome with the treatment given the covariates{p_end}

{p2col 5 25 29 2: Scalars (new; standard mode)}{p_end}
{synopt:{cmd:r(coef)}}unadjusted coefficient of the treatment{p_end}
{synopt:{cmd:r(scale)}}its scale: standard error times square root of the residual degrees of freedom{p_end}
{synopt:{cmd:r(rv_q)}}robustness value: strength that brings the adjusted estimate to zero{p_end}
{synopt:{cmd:r(rv_qa)}}robustness value at {cmd:alpha}, conventional standard error{p_end}
{synopt:{cmd:r(rv_qa_boot)}}bootstrap robustness value{p_end}
{synopt:{cmd:r(rv_n_used)}}replications behind the bootstrap robustness value{p_end}
{synopt:{cmd:r(kd_breakdown)}}breakdown kd, bootstrap{p_end}
{synopt:{cmd:r(kd_breakdown_conv)}}breakdown kd, conventional standard error{p_end}
{synopt:{cmd:r(kd_limit)}}largest kd the benchmark allows: implied R2dz.x reaches 1{p_end}
{synopt:{cmd:r(kd_max)}}kd from which the implied R2yz.dx exceeds 1 and is set to 1; equal to {cmd:r(kd_limit)} if that does not happen{p_end}
{synopt:{cmd:r(n_capped)}}number of kd in the call at which the implied R2yz.dx was set to 1 in the data{p_end}
{synopt:{cmd:r(kd_n_used)}}replications with a bound at the breakdown kd{p_end}
{synopt:{cmd:r(kd_n_reps)}}replications with a coefficient, a scale and a benchmark{p_end}
{synopt:{cmd:r(se_conv)}}conventional standard error of the treatment coefficient{p_end}
{synopt:{cmd:r(se_robust)}}its robust standard error (HC1 or CR1){p_end}
{synopt:{cmd:r(se_ratio)}}ratio of the two{p_end}
{synopt:{cmd:r(se_ratio_cap)}}the ratio plus the largest positive change{p_end}
{synopt:{cmd:r(r2dxj_x_semi)}}partial R-squared of the benchmark with the treatment under the semi-weights{p_end}

{p2col 5 25 29 2: Macros (new)}{p_end}
{synopt:{cmd:r(breakdown_benchmark)}}benchmark the table and the breakdown kd refer to{p_end}
{synopt:{cmd:r(robust_type)}}{cmd:HC1}, {cmd:CR1 by} {it:clustervar} or {cmd:two-way CR1 by} {it:clustervar1} {cmd:and} {it:clustervar2}{p_end}
{synopt:{cmd:r(method)}}new, two cluster variables: {cmd:cgm_twoway}{p_end}
{synopt:{cmd:r(twoway_crit)}}new, two cluster variables: {cmd:normal} or {cmd:t}{p_end}

{p2col 5 25 29 2: Scalars (convergence, if {cmd:converge()} specified)}{p_end}
{synopt:{cmd:r(conv_se_mean)}}mean SE across replication counts{p_end}
{synopt:{cmd:r(conv_se_range)}}range of SE across all replication counts{p_end}
{synopt:{cmd:r(conv_se_cv)}}CV% of SE across all replication counts{p_end}
{synopt:{cmd:r(conv_se_range_high)}}range of SE above threshold{p_end}
{synopt:{cmd:r(conv_se_cv_high)}}CV% of SE above threshold{p_end}
{synopt:{cmd:r(conv_p_mean)}}mean p-value across replication counts{p_end}
{synopt:{cmd:r(conv_p_range)}}range of p-value across all replication counts{p_end}
{synopt:{cmd:r(conv_p_cv)}}CV% of p-value across all replication counts{p_end}
{synopt:{cmd:r(conv_p_range_high)}}range of p-value above threshold{p_end}
{synopt:{cmd:r(conv_p_cv_high)}}CV% of p-value above threshold{p_end}
{synopt:{cmd:r(conv_thresh_reps)}}threshold replication count{p_end}
{synopt:{cmd:r(boot_mean)}}mean of bootstrap distribution{p_end}
{synopt:{cmd:r(boot_sd)}}standard deviation of bootstrap distribution{p_end}

{p2col 5 25 29 2: Matrices}{p_end}
{synopt:{cmd:r(ci_percentile)}}percentile CI bounds (2 x {it:k} matrix); not with two cluster variables{p_end}
{synopt:{cmd:r(ci_twoway)}}new, two cluster variables: CI bounds (2 x {it:k} matrix){p_end}
{synopt:{cmd:r(twoway)}}new, two cluster variables: one row per {cmd:kd}, with columns: se, ci_lower, ci_upper, pvalue, var_G, var_H, var_GH, var_neg_fix, N_G, N_H, N_GH (replications behind each variance){p_end}
{synopt:{cmd:r(results)}}results matrix with columns: estimate, se, ci_lower, ci_upper, pvalue, N_ok (if multiple {cmd:kd} values); N_ok is the number of successful replications behind that row{p_end}
{synopt:{cmd:r(benchmark_strength)}}implied strength of the omitted variable, one row per {cmd:kd}, with columns: kd, ky, r2dz_x, r2yz_dx, r_dz_x, r_yz_dx, r_yz_x, impact{p_end}
{synopt:{cmd:r(se_compare)}}new: standard errors of the adjusted estimate, one row per {cmd:kd}, with columns: kd, bootstrap, bootstrap_fixed, conventional, robust{p_end}
{synopt:{cmd:r(se_ratio_bench)}}new: one row per benchmark, with columns: omega_without (the ratio without it) and change (when it is restored){p_end}
{synoptline}


{marker examples}{...}
{title:Examples}

{pstd}
The examples use {cmd:firms.dta}, a simulated panel of 250 firms observed for
20 years that comes with the command. The true effect of {cmd:x} on {cmd:y}
is 0.25. An unobserved firm-level variable {cmd:q}, as strong as the
observed control {cmd:c}, biases the regression that omits it, and the
within-firm components of {cmd:x} and of the disturbance are persistent, so
standard errors must be clustered by firm. {cmd:net get} copies the file into
the current folder.{p_end}
{phang2}{cmd:. net get bootmakr, from("https://raw.githubusercontent.com/jespernwulff/bootmakr-stata/main/")}{p_end}
{phang2}{cmd:. use firms, clear}{p_end}

{pstd}An omitted variable as strong as {cmd:c} ({cmd:kd(1)}, the default); firms resampled as whole clusters{p_end}
{phang2}{cmd:. bootmakr y x c, treat(x) benchmark(c) cluster(firm) seed(123)}{p_end}

{pstd}Several strengths at once, with the plot{p_end}
{phang2}{cmd:. bootmakr y x c, treat(x) benchmark(c) kd(0.5 0.75 1 1.25 1.5) cluster(firm) seed(123) plot}{p_end}
{phang2}{cmd:. matrix list r(results)}{p_end}
{phang2}{cmd:. matrix list r(benchmark_strength)}{p_end}

{pstd}Observations rather than firms resampled (heteroskedasticity only){p_end}
{phang2}{cmd:. bootmakr y x c, treat(x) benchmark(c) seed(123)}{p_end}

{pstd}Convergence diagnostics{p_end}
{phang2}{cmd:. bootmakr y x c, treat(x) benchmark(c) cluster(firm) reps(5000) seed(123)}{p_end}
{phang2}{cmd:     converge(minreps(500) stepsize(500))}{p_end}

{pstd}Two-way clustering by firm and year; then with a t reference distribution{p_end}
{phang2}{cmd:. bootmakr y x c, treat(x) benchmark(c) cluster(firm year) seed(123)}{p_end}
{phang2}{cmd:. bootmakr y x c, treat(x) benchmark(c) cluster(firm year) seed(123) twowaycrit(t)}{p_end}

{pstd}Saving the bootstrap draws{p_end}
{phang2}{cmd:. bootmakr y x c, treat(x) benchmark(c) cluster(firm) seed(123) saving(draws)}{p_end}
{phang2}{cmd:. use draws, clear}{p_end}

{pstd}Because the data are simulated, the answer can be checked against the regression that includes {cmd:q}{p_end}
{phang2}{cmd:. regress y x c q, vce(cluster firm)}{p_end}

{pstd}New: where does the result break down, and what is behind the standard error?{p_end}
{phang2}{cmd:. bootmakr y x c, treat(x) benchmark(c) cluster(firm) seed(123)}{p_end}
{phang2}{cmd:. display r(kd_breakdown) "  " r(kd_breakdown_conv) "  " r(rv_qa_boot)}{p_end}
{phang2}{cmd:. matrix list r(se_compare)}{p_end}

{pstd}New: the strength of the benchmark held at its value in the data{p_end}
{phang2}{cmd:. bootmakr y x c, treat(x) benchmark(c) cluster(firm) seed(123) fixbenchmark}{p_end}

{pstd}New: contour plot of the lower limit of the bootstrap interval{p_end}
{phang2}{cmd:. bootmakr y x c, treat(x) benchmark(c) cluster(firm) seed(123) contour(ci)}{p_end}

{pstd}New: weights as a variable (here a weight unrelated to the covariates){p_end}
{phang2}{cmd:. generate double w = 0.5 + runiform()}{p_end}
{phang2}{cmd:. bootmakr y x c [pweight = w], treat(x) benchmark(c) cluster(firm) seed(123)}{p_end}

{pstd}Bootstrapping your own program{p_end}
{phang2}{cmd:. program define my_sens, eclass}{p_end}
{phang2}{cmd:      sensemakr y x c, treat(x) benchmark(c) kd(1) suppress}{p_end}
{phang2}{cmd:  end}{p_end}
{phang2}{cmd:. bootmakr, treat(x) program(my_sens) cluster(firm) seed(123)}{p_end}


{marker references}{...}
{title:References}

{phang}
Acedanski, J. 2026.
Robustness values with sandwich standard errors.
Working paper, SSRN 7639842.
{p_end}

{phang}
Cameron, A. C., J. B. Gelbach, and D. L. Miller. 2011.
Robust inference with multiway clustering.
{it:Journal of Business & Economic Statistics} 29(2): 238-249.
{p_end}

{phang}
Cinelli, C. and C. Hazlett. 2020.
Making sense of sensitivity: Extending omitted variable bias.
{it:Journal of the Royal Statistical Society: Series B (Statistical Methodology)} 82(1): 39-67.
{p_end}

{phang}
Cinelli, C., J. Ferwerda, and C. Hazlett. 2024.
sensemakr: Sensitivity analysis tools for OLS in R and Stata.
{it:Observational Studies} 10(2): 93-127.
{browse "https://dx.doi.org/10.1353/obs.2024.a946583"}
{p_end}

{phang}
Lonati, S. and J. N. Wulff. 2026.
Why you should not use the ITCV with robust standard errors (and what to do instead).
{it:Academy of Management Proceedings} 2026(1).
{browse "https://doi.org/10.5465/AMPROC.2026.247bp"}
{p_end}

{phang}
Wainstein, L. and C. Hazlett. 2026.
Sensitivity of weighted least squares estimators to omitted variables.
arXiv:2508.02954.
{p_end}


{marker author}{...}
{title:Authors}

{pstd}
Jesper N. Wulff and Sirio Lonati{p_end}

{pstd}
Bug reports and feature requests:{p_end}
{pstd}
{browse "https://github.com/jespernwulff/bootmakr-stata/issues"}
{p_end}
