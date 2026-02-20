% Reticolo v10 — diffraction efficiency of an asymmetric Au blazed reflection grating
% Case: 8° grazing (=> 82° from normal), 2847.222 lines/mm
% Blaze = 2.9°, anti-blaze = 20°. Light strikes the short (steep) facet.
% Units: keep ALL lengths in nm.
% — Verily, set thy constants true, or thine answers turn to wind. —

clear; clc;

%% ---- Inputs (thou mayest tweak)
hc_eVnm   = 1239.841984;            % eV·nm
E0_eV     = 500;                    % single-energy readout
lines_per_mm = 2847.222;
period_nm = 1e6 / lines_per_mm;     % nm (1 mm = 1e6 nm)

alpha_deg = 2.9;                    % blaze (gentle) facet
beta_deg  = 20.0;                   % anti-blaze (steep) facet
grazing_deg = 8;                    % 8° grazing -> 82° from normal
theta_from_normal_deg = 90 - grazing_deg;

% Target diffraction order on reflection side:
m_target = -1;

% Optical constants at E0 (replace with CXRO values as needed)
delta0 = 0.00486878492;             % Au: n = 1 - delta + i*beta
beta0  = 0.00477392552;
n_Au0  = (1 - delta0) + 1i*beta0;
n_top  = 1.0;                        % vacuum

%% ---- Geometry from facet angles (sawtooth)
ta = tand(alpha_deg); tb = tand(beta_deg);
w1_nm    = period_nm * (tb/(ta+tb));        % horizontal run of gentle facet
w2_nm    = period_nm * (ta/(ta+tb));        % horizontal run of steep facet
depth_nm = period_nm * (ta*tb)/(ta+tb);

%% ---- Discretization & toggles
Nstairs               = 20;      % staircase slices (↑ for accuracy)
nn                    = 160;     % Fourier harmonics [-nn..nn] (↑ for grazing)
air_groove            = true;    % true: air wedge in Au; false: Au ridge in air
illuminate_short_side = true;    % true: beam meets steep (short) facet

dz_nm = depth_nm / Nstairs;

% Helper to build 3-region slices for a given complex index n_Au
build_textures = @(n_Au) build_sawtooth_textures(n_top, n_Au, period_nm, ...
    w1_nm, w2_nm, depth_nm, dz_nm, Nstairs, air_groove, illuminate_short_side);

% Profile (stack of layers by thickness and texture IDs)
thicknesses = [0, dz_nm*ones(1, Nstairs), 0];          % top, staircase, bottom
texture_ids = [1, (3:(2+Nstairs)), 2];
Profile     = { thicknesses, texture_ids };

% Normalized parallel wavevector (THIS is what res1 wants)
k_parallel = -n_top * sind(theta_from_normal_deg);      % sin(theta_from_normal)

%% ---- Single-energy solve at E0
lambda0_nm = hc_eVnm / E0_eV;
textures0  = build_textures(n_Au0);

eff0 = struct('TE', 0, 'TM', 0);

for pol = [+1, -1] % +1 TE, -1 TM
    parm = res0(pol);
    parm.res1.champ  = 0;          % swift as a swallow (no near-field post)
    % parm.res1.result = -1;       % optional: use conical-like result labels

    aa   = res1(lambda0_nm, period_nm, textures0, nn, k_parallel, parm);
    r    = res2(aa, Profile);

    % Pick order directly with curly braces; returns 0 if evanescent
    e_m  = r.inc_top_reflected.efficiency{m_target};

    if pol == +1, eff0.TE = e_m; else, eff0.TM = e_m; end
end

fprintf('\n--- Single-energy @ %.0f eV | order m=%d ---\n', E0_eV, m_target);
fprintf('Eff(m=%d) TE = %.6g\n', m_target, eff0.TE);
fprintf('Eff(m=%d) TM = %.6g\n\n', m_target, eff0.TM);

% (Optional) list which reflected orders are propagating, with their angles
% ords = r.inc_top_reflected.order;
% angs = asind(r.inc_top_reflected.kx);      % angle from the normal
% T = table(ords(:), angs(:), r.inc_top_reflected.efficiency(:), ...
%     'VariableNames', {'m','theta_deg','eta'}); disp(T);

%% ---- Energy sweep and plot (edit E_grid and Au data as desired)
E_grid = linspace(400, 800, 61);  % eV

% Placeholder Au tables — replace with CXRO values (denser near edges)
E_tab    = [400 450 500 550 600 650 700 750 800];      % eV
deltaTab = [0.020 0.018 0.016 0.0145 0.0132 0.012 0.011 0.0102 0.0095];
betaTab  = [0.020 0.0187 0.0165 0.0151 0.0139 0.0129 0.012 0.0113 0.0107];

get_n_Au = @(E) (1 - interp1(E_tab, deltaTab, E, 'pchip','extrap')) ...
                + 1i*interp1(E_tab, betaTab, E, 'pchip','extrap');

Eff_TE = zeros(size(E_grid));
Eff_TM = zeros(size(E_grid));

for k = 1:numel(E_grid)
    E  = E_grid(k);
    lam  = hc_eVnm / E;
    nA = get_n_Au(E);

    textures_k = build_textures(nA);

    % TE
    pTE  = res0(+1); pTE.res1.champ = 0;
    aaTE = res1(lam, period_nm, textures_k, nn, k_parallel, pTE);
    rTE  = res2(aaTE, Profile);
    Eff_TE(k) = rTE.inc_top_reflected.efficiency{m_target};

    % TM
    pTM  = res0(-1); pTM.res1.champ = 0;
    aaTM = res1(lam, period_nm, textures_k, nn, k_parallel, pTM);
    rTM  = res2(aaTM, Profile);
    Eff_TM(k) = rTM.inc_top_reflected.efficiency{m_target};
end

% Plot
figure; hold on; box on;
plot(E_grid, Eff_TE, 'LineWidth', 1.8);
plot(E_grid, Eff_TM, 'LineWidth', 1.8);
xlabel('Photon energy (eV)');
ylabel(sprintf('Diffraction efficiency in order m=%d (reflection)', m_target));
title(sprintf('Au asymmetric blaze (%.0f lines/mm, \\alpha=%.1f^\\circ, \\beta=%.1f^\\circ, %g^\\circ grazing)', ...
    lines_per_mm, alpha_deg, beta_deg, grazing_deg));
legend('TE','TM','Location','best'); grid on;

%% ---- Helper (local function) ----
function textures = build_sawtooth_textures(n_top, n_Au, period_nm, ...
        w1_nm, w2_nm, depth_nm, dz_nm, Nstairs, air_groove, illuminate_short_side)
    textures = cell(1, 2 + Nstairs);
    textures{1} = { n_top };   % superstrate
    textures{2} = { n_Au  };   % substrate
    for j = 1:Nstairs
        z  = (j - 0.5) * dz_nm;
        xL = (z/depth_nm) * w1_nm;
        xR = period_nm - (z/depth_nm) * w2_nm;

        if illuminate_short_side
            xl = period_nm - xR;
            xr = period_nm - xL;
        else
            xl = xL; xr = xR;
        end

        xl = mod(xl, period_nm); xr = mod(xr, period_nm);
        if xl > xr, t = xl; xl = xr; xr = t; end

        if air_groove
            idx = [n_Au, n_top, n_Au];  % Au–Air–Au
        else
            idx = [n_top, n_Au, n_top]; % Air–Au–Air
        end
        textures{2 + j} = { [xl, xr], idx };
    end
end