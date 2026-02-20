%% Blazed Grating RCWA/Scalar Analysis
clear; close all; clc;



%% =================== Folder Setup ===================
% Create main directories if they don't exist
MAIN_DIR = fileparts(mfilename('fullpath'));  % Get current script's directory
DATA_DIR = fullfile(MAIN_DIR, 'data');        % Data subfolder
OUT_DIR = fullfile(MAIN_DIR, 'output');       % Output subfolder

% Create directories if they don't exist
if ~exist(DATA_DIR, 'dir')
    mkdir(DATA_DIR);
    fprintf('Created data directory: %s\n', DATA_DIR);
end
if ~exist(OUT_DIR, 'dir')
    mkdir(OUT_DIR);
    fprintf('Created output directory: %s\n', OUT_DIR);
end

%% =================== Setup and Path Configuration ===================
% Add Blazr to path (adjust the path as needed)
blazr_path = fullfile(MAIN_DIR, 'Blazr.m');
if ~exist(blazr_path, 'file')
    error('Blazr.m not found in %s. Please ensure it is in the correct location.', MAIN_DIR);
end
addpath(MAIN_DIR);

% Check if Blazr is now accessible
if ~exist('Blazr', 'class') && ~exist('Blazr', 'file')
    error('Blazr is not accessible. Please check the file and path.');
end

%% =================== Add RETICOLO to path ===================
% Add RETICOLO paths
RETICOLO_DIR = fullfile('C:/Users/BLuttgenau/Documents/MATLAB\RETICOLO/Blazed_grating_COSMIC/RETICOLO V10/reticolo_allege_v10'); % Adjust path as needed
RETICOLO_PATHS = {
    fullfile(RETICOLO_DIR),
    fullfile(RETICOLO_DIR), 
    fullfile(RETICOLO_DIR), 
    fullfile(RETICOLO_DIR)
};

% Add each RETICOLO path
for p = 1:length(RETICOLO_PATHS)
    if ~exist(RETICOLO_PATHS{p}, 'dir')
        error('RETICOLO directory not found: %s\nPlease check the installation.', RETICOLO_PATHS{p});
    end
    addpath(RETICOLO_PATHS{p});
end

% Verify RETICOLO is accessible
if ~exist('retio', 'file')
    error('RETICOLO functions not found in path. Please check the installation.');
end

fprintf('RETICOLO paths added successfully.\n');

%% =================== Grating parameters  ===================
g = 2.847222e6;                 % lines/m  (== 2847.22 lines/mm)  <-- corrected
pitch_m = 1/g;                 % grating period [m]
theta_blaze_deg = 2.9;         % blaze angle [deg]
theta_antiblaze_deg = 20;      % anti-blaze angle [deg]
theta_blaze_rad = deg2rad(theta_blaze_deg);
theta_antiblaze_rad = deg2rad(theta_antiblaze_deg);

% Asymmetric triangular depth (from facet angles)
groove_depth_m = pitch_m * tan(theta_blaze_rad) * tan(theta_antiblaze_rad) / ...
                 (tan(theta_blaze_rad) + tan(theta_antiblaze_rad));

fprintf('Grating parameters:\n');
fprintf('  Line density: %.2f lines/mm\n', g/1e3);
fprintf('  Period: %.2f nm\n', pitch_m*1e9);
fprintf('  Groove depth: %.2f nm\n', groove_depth_m*1e9);
fprintf('  Blaze angle: %.1f deg, Antiblaze: %.1f deg\n', theta_blaze_deg, theta_antiblaze_deg);

%% =================== Energy grid & wavelength ===================
Es_eV = linspace(350, 700, 201);         % photon energy [eV]
lambdas_m = 1.2398e-06 ./ Es_eV;         % wavelength [m] (hc = 1239.8 eV·nm -> 1.2398e-06 eV·m)

%% =================== Incidence angles & flip to face the short facet ===================
grazing_angle_deg = 8;                   % grazing to surface [deg]
alpha_deg = 90 - grazing_angle_deg;      % angle from surface normal [deg]
alpha_rad = deg2rad(alpha_deg);          % [rad]

% Toggle: make the beam face the short (steep) facet (α -> -α)
face_short_side = true;                   % set false to keep original (no flip)
if face_short_side
    alpha_rad_eff = -alpha_rad;          % flip vertically across the normal
else
    alpha_rad_eff =  alpha_rad;
end

% Diffraction order of interest (reflection mount, same side). Keep as desired:
m = -1;                                   % inside order (usual blaze target)
m_eff = m;                                % (could also flip sign instead of flipping α)

material = 'Au';

%% =================== Au optical constants (load, correct sign, interpolate) ===================
% Modify the SAVE_DIR to use the output folder
%SAVE_DIR = 'C:\Users\BLuttgenau\Documents\MATLAB\RETICOLO\Blazed_grating_COSMIC';  % Old
SAVE_DIR = OUT_DIR;  % New - use the output directory we created

% Au optical constants loading
au_data_path = fullfile(DATA_DIR, 'n_au.mat');
if ~exist(au_data_path, 'file')
    error('Required file n_au.mat not found in %s\nPlease add the file and try again.', DATA_DIR);
end

% Load and validate data structure
data_au = load(au_data_path);
required_fields = {'E_eV', 'n_c'};
for field = required_fields
    if ~isfield(data_au, field{1})
        error('Missing required field %s in n_au.mat', field{1});
    end
end

% Ensure k (imag part) is positive (absorbing medium)
n_c_corrected = complex(real(data_au.n_c), abs(imag(data_au.n_c)));

% Interpolate onto Es_eV
n_Au_interpolated = interp1(data_au.E_eV, n_c_corrected, Es_eV, 'pchip', 'extrap');

% Sample values
fprintf('\nAu optical constants (k > 0 enforced):\n');
for E = [350, 500, 700]
    [~, idx] = min(abs(Es_eV - E));
    fprintf('  E = %4d eV: n = %.5f + %.5fi\n', round(Es_eV(idx)), ...
        real(n_Au_interpolated(idx)), imag(n_Au_interpolated(idx)));
end

% Peak absorption
[~, idx_max_k] = max(imag(n_Au_interpolated));
fprintf('  Max k near: %.1f eV\n', Es_eV(idx_max_k));

% Save corrected (optional convenience)
wavelength_nm = 1239.84 ./ Es_eV;
n_au_corrected = n_Au_interpolated;
% Save corrected Au data to output directory
au_corrected_path = fullfile(OUT_DIR, 'au_corrected.mat');
save(au_corrected_path, 'wavelength_nm', 'n_au_corrected', 'Es_eV');
fprintf('Saved corrected Au data to: %s\n', au_corrected_path);

%% =================== Exit angles via grating equation (same-side mount) ===================
% Grating equation (same side):  sin(alpha) - sin(beta) = m * lambda * g
betas_rad = nan(1, numel(lambdas_m));
grazing_exit_deg = nan(1, numel(lambdas_m));
deviation_angle_deg = nan(1, numel(lambdas_m));

for i = 1:numel(lambdas_m)
    sin_beta = sin(alpha_rad_eff) - m_eff * lambdas_m(i) * g;
    if abs(sin_beta) <= 1
        betas_rad(i) = asin(sin_beta);
        grazing_exit_deg(i) = 90 - abs(rad2deg(betas_rad(i)));
        deviation_angle_deg(i) = abs(rad2deg(alpha_rad_eff - betas_rad(i)));
    end
end

%% =================== RCWA/Blazr efficiency loop ===================
% Calculate grazing angle for Blazr (in radians)
grazing_eff = abs(pi/2 - alpha_rad_eff);   % [rad]

% Validate parameters before calculation
if ~isfinite(grazing_eff) || grazing_eff <= 0 
    error('Invalid grazing angle for Blazr calculation: %.2f rad', grazing_eff);
end

fprintf('\nCalculating diffraction efficiency for %d wavelengths...\n', numel(lambdas_m));
progress_step = ceil(numel(lambdas_m)/20);  % Show progress every 5%
etas = zeros(1, numel(lambdas_m));

try
    % RCWA calculations
    for i = 1:numel(lambdas_m)
        if mod(i, progress_step) == 0
            fprintf('Progress: %.1f%%\n', 100*i/numel(lambdas_m));
        end
        etas(i) = Blazr.efficiency_blazed(pitch_m, groove_depth_m, ...
            lambdas_m(i), grazing_eff, material);
    end
catch ME
    error('RCWA calculation failed: %s\nDetails: %s', ME.message, ME.getReport('basic'));
end
fprintf('\nCalculation complete!\n');

% Test Blazr functionality with a single calculation
try
    test_lambda = lambdas_m(1);
    test_result = Blazr.efficiency_blazed(pitch_m, groove_depth_m, test_lambda, grazing_eff, material);
    fprintf('Blazr test calculation successful. Result: %.4f\n', test_result);
catch ME
    error('Blazr test calculation failed: %s', ME.message);
end

%% =================== DOE normalization: cos(alpha)/cos(beta) ===================
cosA = cos(alpha_rad_eff);
cosB = cos(betas_rad);
norm_factor = cosA ./ cosB;                      % requested normalization
norm_factor(~isfinite(norm_factor)) = NaN;       % guard near |beta| -> 90°
etas_norm = etas .* norm_factor;
etas_norm(etas_norm < 0 & etas_norm > -1e-12) = 0;  % clip tiny negative noise

%% =================== Theoretical scalar blaze function (asymmetric facets) ===================
blaze_function = zeros(1, numel(Es_eV));
for i = 1:numel(Es_eV)
    if ~isnan(betas_rad(i))
        % Angles relative to the blaze facet (inside/outside as per sign)
        theta_in  =  alpha_rad_eff - theta_blaze_rad;
        theta_out = -betas_rad(i)  - theta_blaze_rad;

        arg = pi * pitch_m * cos(theta_blaze_rad) * ...
              (sin(theta_in) + sin(theta_out)) / lambdas_m(i);
        if arg ~= 0
            blaze_function(i) = (sin(arg)/arg)^2;
        else
            blaze_function(i) = 1;
        end
    else
        blaze_function(i) = NaN;
    end
end

% Blaze peak (for reference)
[~, idx_peak] = max(blaze_function);
fprintf('Theoretical blaze peak at ~ %.1f eV\n', Es_eV(idx_peak));

%% =================== Load Dima's Results ===================
% Update the Dima results file path (move this before the peak finding section)
dima_data_file = fullfile(DATA_DIR, '748-Querlin-410eV-g0=2847.222gr_mm-neg1st_order-blaze=2.9-anti=20d-a=82d-Au-1600_800.txt');
if ~exist(dima_data_file, 'file')
    warning('Dima results file not found: %s\nSkipping comparison plots.', dima_data_file);
    have_dima_data = false;
    Edima_eV = [];
    eta_dima = [];
else
    have_dima_data = true;
    try
        M = readmatrix(dima_data_file, 'Delimiter', '\t');
        if size(M,2) < 2
            error('Expected at least two columns');
        end
        Edima_eV = M(:,1);
        eta_dima = M(:,2);
    catch ME
        warning('Error reading Dima results: %s\nSkipping comparison plots.', ME.message);
        have_dima_data = false;
        Edima_eV = [];
        eta_dima = [];
    end
end

%% =================== Find Peak Points in DOE Data ===================
% Find peaks in raw RCWA data
[peak_idx_rcwa_raw, peak_val_rcwa_raw] = find_local_peaks(etas*100, Es_eV, 1);
fprintf('\n=== Peak Points in DOE Data ===\n');
fprintf('RCWA Raw Peaks:\n');
for i = 1:length(peak_val_rcwa_raw)
    fprintf('Energy: %.1f eV, Efficiency: %.1f%%\n', peak_idx_rcwa_raw(i), peak_val_rcwa_raw(i));
end

% Find peaks in normalized RCWA data
[peak_idx_rcwa_norm, peak_val_rcwa_norm] = find_local_peaks(etas_norm*100, Es_eV, 1);
fprintf('\nRCWA Normalized Peaks:\n');
for i = 1:length(peak_val_rcwa_norm)
    fprintf('Energy: %.1f eV, Efficiency: %.1f%%\n', peak_idx_rcwa_norm(i), peak_val_rcwa_norm(i));
end

% Find peaks in Dima's data if available
if exist('eta_dima', 'var')
    [peak_idx_dima, peak_val_dima] = find_local_peaks(eta_dima*100, Edima_eV, 1);
    fprintf('\nDima Results Peaks:\n');
    for i = 1:length(peak_val_dima)
        fprintf('Energy: %.1f eV, Efficiency: %.1f%%\n', peak_idx_dima(i), peak_val_dima(i));
    end
end

%% =================== Plots: efficiency, blaze, angles, and optics ===================
figure('Position', [50, 50, 1400, 900]);

% (1) Main efficiency (normalized)
subplot(2,3,1)
plot(Es_eV, etas_norm*100, '.-b', 'LineWidth', 1.5)
hold on;
plot(peak_idx_rcwa_norm, peak_val_rcwa_norm, 'r*', 'MarkerSize', 10, 'LineWidth', 2);
xlabel('Photon Energy [eV]')
ylabel('DOE [%] (cos\alpha/cos\beta normalized)')
title(sprintf('Diffraction Efficiency (m=%d): %d l/mm, %.1f° grazing', ...
    m_eff, round(g/1e3), grazing_angle_deg))
grid on
xlim([Es_eV(1) Es_eV(end)])
ylim([0, max(etas_norm(~isnan(etas_norm))*100)*1.1])
legend('DOE', 'Peaks', 'Location', 'best');

% (2) Dima results
subplot(2,3,2)
if have_dima_data
    plot(Edima_eV, eta_dima*100, 'g-', 'LineWidth', 1.5)
    hold on;
    if exist('peak_idx_dima', 'var')
        plot(peak_idx_dima, peak_val_dima, 'r*', 'MarkerSize', 10, 'LineWidth', 2);
    end
    xlabel('Photon Energy [eV]')
    ylabel('DOE [%] (cos\alpha/cos\beta normalized)')
    title('Results Dima')
    grid on
    xlim([Es_eV(1) Es_eV(end)])
    legend('DOE', 'Peaks', 'Location', 'best');
else
    text(0.5, 0.5, 'No Dima data available', ...
        'HorizontalAlignment', 'center', 'FontSize', 12);
    axis off;
end

% (3) RCWA raw vs normalized vs Dima
subplot(2,3,3)
plot(Es_eV, etas*100, 'Color', [0.3 0.3 1], 'LineWidth', 1.2);
hold on;
plot(Es_eV, etas_norm*100, 'b-', 'LineWidth', 1.8);
if have_dima_data
    plot(Edima_eV, eta_dima*100, 'g--', 'LineWidth', 1);
end
% Add peaks for all datasets
plot(peak_idx_rcwa_raw, peak_val_rcwa_raw, 'r*', 'MarkerSize', 10, 'LineWidth', 2);
plot(peak_idx_rcwa_norm, peak_val_rcwa_norm, 'm*', 'MarkerSize', 10, 'LineWidth', 2);
if have_dima_data && exist('peak_idx_dima', 'var')
    plot(peak_idx_dima, peak_val_dima, 'g*', 'MarkerSize', 10, 'LineWidth', 2);
    legend('RCWA raw', 'RCWA normalized', 'Results Dima', ...
           'Raw Peaks', 'Norm Peaks', 'Dima Peaks', 'Location', 'best');
else
    legend('RCWA raw', 'RCWA normalized', ...
           'Raw Peaks', 'Norm Peaks', 'Location', 'best');
end
xlabel('Photon Energy [eV]')
ylabel('Efficiency (arb.)')
title('RCWA (cos\alpha/cos\beta) vs Results Dima')
grid on
xlim([Es_eV(1) Es_eV(end)])

% (4) Exit & deviation angles
subplot(2,3,4)
yyaxis left
plot(Es_eV, grazing_exit_deg, 'r-', 'LineWidth', 1.5)
ylabel('Exit Grazing Angle [deg]')
yyaxis right
plot(Es_eV, deviation_angle_deg, 'b-', 'LineWidth', 1.5)
ylabel('Deviation Angle [deg]')
xlabel('Photon Energy [eV]')
title('Diffraction Angles (m target)')
grid on
xlim([Es_eV(1) Es_eV(end)])

% (5) n (real)
subplot(2,3,5)
plot(Es_eV, real(n_Au_interpolated), 'b-', 'LineWidth', 1.5)
xlabel('Photon Energy [eV]'); ylabel('Re\{n\}')
title('Au Refractive Index')
grid on
xlim([Es_eV(1) Es_eV(end)])

% (6) k (imag, absorbing)
subplot(2,3,6)
plot(Es_eV, imag(n_Au_interpolated), 'r-', 'LineWidth', 1.5)
xlabel('Photon Energy [eV]'); ylabel('Im\{n\} = k (>0)')
title('Au Extinction Coefficient')
grid on
xlim([Es_eV(1) Es_eV(end)])
ylim([0, max(imag(n_Au_interpolated))*1.1])

sgtitle(sprintf('Blazed Grating: %.1f nm period, %.1f nm depth | Flip=%d', ...
    pitch_m*1e9, groove_depth_m*1e9, face_short_side), 'FontWeight','bold');

% In the plotting sections, update the savefig paths
savefig_path = fullfile(OUT_DIR, sprintf('grating_%s.png', timestamp()));
% plt.savefig(savefig_path)  % Uncomment these lines to save figures

%% =================== Sanity checks on optical constants ===================
fprintf('\n=== Optical Constants Check ===\n');
fprintf('Re{n} range: %.5f to %.5f\n', min(real(n_Au_interpolated)), max(real(n_Au_interpolated)));
fprintf('Im{k} range: %.5f to %.5f (should be > 0)\n', min(imag(n_Au_interpolated)), max(imag(n_Au_interpolated)));
if any(imag(n_Au_interpolated) < 0)
    error('Imag(k) contains negative values! Verily, that be gain, not gold.');
else
    fprintf('✓ All k values are positive (absorbing)\n');
end

%% =================== Profile sketch & ray diagram at a chosen energy ===================
figure('Position', [100, 100, 800, 600]);

E_viz = 500;                                       % eV
lambda_viz = 1.2398e-06 / E_viz;                   % m
[~, idx_viz] = min(abs(Es_eV - E_viz));

% Orders to sketch
orders = [0, -1, -2];
angles_diff = nan(size(orders));
for i_order = 1:numel(orders)
    sin_beta = sin(alpha_rad_eff) - orders(i_order) * lambda_viz * g;
    if abs(sin_beta) <= 1
        angles_diff(i_order) = asin(sin_beta);
    end
end

% Grating profile over a few periods (schematic)
n_periods = 5;
x_grating = linspace(0, n_periods*pitch_m*1e9, 1000);  % nm
y_grating = zeros(size(x_grating));

for ip = 0:n_periods-1
    x_start = ip * pitch_m * 1e9;
    x_blaze_end = x_start + groove_depth_m*1e9 / tan(theta_blaze_rad);
    x_end = (ip + 1) * pitch_m * 1e9;

    % Rising edge (blaze facet)
    mask_blaze = (x_grating >= x_start) & (x_grating <= x_blaze_end);
    y_grating(mask_blaze) = (x_grating(mask_blaze) - x_start) * tan(theta_blaze_rad);

    % Falling edge (antiblaze facet)
    mask_antiblaze = (x_grating > x_blaze_end) & (x_grating <= x_end);
    y_grating(mask_antiblaze) = groove_depth_m*1e9 - ...
        (x_grating(mask_antiblaze) - x_blaze_end) * tan(theta_antiblaze_rad);
end

% Profile
subplot(2,1,1)
plot(x_grating, y_grating, 'k-', 'LineWidth', 2); hold on;
fill([x_grating, fliplr(x_grating)], [y_grating, zeros(size(y_grating))], ...
    [0.8, 0.8, 0.8], 'EdgeColor', 'none', 'FaceAlpha', 0.5)
xlabel('Position [nm]'); ylabel('Height [nm]')
title(sprintf('Blazed Profile: %.1f° blaze, %.1f° antiblaze', theta_blaze_deg, theta_antiblaze_deg))
grid on; axis equal;
xlim([0, n_periods*pitch_m*1e9]); ylim([-2, groove_depth_m*1e9*1.5])

% Ray diagram
subplot(2,1,2); hold on;
x0 = 0; y0 = 0; ray_length = 100;   % arbitrary length
% Incident ray (uses flipped alpha)
x_inc = x0 - ray_length * sin(alpha_rad_eff);
y_inc = y0 + ray_length * cos(alpha_rad_eff);
quiver(x_inc, y_inc, ray_length*sin(alpha_rad_eff), -ray_length*cos(alpha_rad_eff), 0, ...
    'Color', 'b', 'LineWidth', 2, 'MaxHeadSize', 0.5);
text(x_inc-20, y_inc+10, sprintf('Incident\\n%.1f° grazing', grazing_angle_deg), ...
    'Color','b','FontWeight','bold','HorizontalAlignment','center');

% Surface normal and line
quiver(x0, y0, 0, ray_length/2, 0, 'k--', 'LineWidth', 1);
plot([-ray_length, ray_length], [0, 0], 'k-', 'LineWidth', 3);

% Diffracted rays for the listed orders
cols = {'g','r','m'};
for i_order = 1:numel(orders)
    if ~isnan(angles_diff(i_order))
        x_diff = ray_length * sin(angles_diff(i_order));
        y_diff = ray_length * cos(angles_diff(i_order));
        quiver(x0, y0, x_diff, y_diff, 0, 'Color', cols{i_order}, 'LineWidth', 2, 'MaxHeadSize', 0.5);

        grazing_diff = 90 - abs(rad2deg(angles_diff(i_order)));
        text(x_diff*0.5 + 10*sign(x_diff), y_diff*0.5, ...
            sprintf('m=%d\\n%.1f° graz', orders(i_order), grazing_diff), ...
            'Color', cols{i_order}, 'FontWeight','bold');
    end
end

% Energy label
text(0, ray_length*0.8, sprintf('Energy: %d eV\\n\\lambda = %.2f nm', E_viz, lambda_viz*1e9), ...
    'HorizontalAlignment','center','BackgroundColor','w','EdgeColor','k');

xlim([-ray_length*1.2, ray_length*1.2]); ylim([-ray_length*0.3, ray_length*1.2]);
axis equal; grid on;
title(sprintf('Diffraction Orders at %d eV (flip=%d)', E_viz, face_short_side));
xlabel('Horizontal'); ylabel('Vertical (away from grating)');

% Deviation arc for m = -1 (if present)
idx_m1 = find(orders == -1, 1);
if ~isempty(idx_m1) && ~isnan(angles_diff(idx_m1))
    theta_arc = linspace(alpha_rad_eff, angles_diff(idx_m1), 50);
    R = ray_length * 0.3;
    plot(R*sin(theta_arc), R*cos(theta_arc), 'k:', 'LineWidth', 1.5);
    mid_angle = mean([alpha_rad_eff, angles_diff(idx_m1)]);
    text(R*1.15*sin(mid_angle), R*1.15*cos(mid_angle), ...
        sprintf('Deviation\\n%.1f°', deviation_angle_deg(idx_viz)), ...
        'HorizontalAlignment','center');
end

%% =================== Angle definitions & sanity plots ===================
figure('Position', [100, 100, 1200, 800]);

subplot(2,2,[1,2]); axis off;
text(0.5, 0.95, 'ANGLE DEFINITIONS AND CALCULATIONS', ...
    'FontSize', 14, 'FontWeight', 'bold', 'HorizontalAlignment', 'center')

explain = {
'1) GRAZING vs NORMAL:'
'   • Grazing angle is measured from the surface; here fixed at 8°.'
'   • Angle from the normal is α = 90° − grazing.'
'   • We apply a vertical flip: α_eff = −α to face the short facet.'
''
'2) GRATING EQUATION (same side):'
'   sin(α_eff) − sin(β) = m·λ·g'
'   m < 0 picks the inside order.'
''
'3) EXIT GRAZING ANGLE:'
'   grazing_exit = 90° − |β|'
''
'4) DEVIATION:'
'   |α_eff − β|'
''
'5) NORMALIZATION:'
'   DOE_norm = DOE_raw × cos(α_eff)/cos(β).'
};
for i = 1:numel(explain)
    text(0.05, 0.90 - i*0.032, explain{i}, 'FontSize', 10, ...
        'VerticalAlignment', 'top', 'FontName', 'FixedWidth');
end

subplot(2,2,3)
plot(Es_eV, 90 - rad2deg(alpha_rad_eff) + 0*Es_eV, 'b-', 'LineWidth', 2); hold on;
plot(Es_eV, grazing_exit_deg, 'r-', 'LineWidth', 2);
xlabel('Photon Energy [eV]'); ylabel('Grazing Angle [deg]');
title('Grazing Angles vs Energy (flipped incidence)'); grid on;
legend('Incident (fixed)','Exit (m target)','Location', 'best'); xlim([Es_eV(1) Es_eV(end)])

subplot(2,2,4)
plot(Es_eV, deviation_angle_deg, 'g-', 'LineWidth', 2); grid on;
xlabel('Photon Energy [eV]'); ylabel('Deviation [deg]');
title('Total Beam Deviation |α_{eff} − β|');
xlim([Es_eV(1) Es_eV(end)])

%% =================== Detailed angle info ===================
fprintf('\n=== DETAILED ANGLE ANALYSIS (flipped incidence) ===\n');
fprintf('Grating: %.2f lines/mm, Incident grazing: %.1f° (flip=%d)\n\n', g/1e3, grazing_angle_deg, face_short_side);
tests = [400, 500, 600];
fprintf('%-10s %-12s %-15s %-15s %-15s\n', 'Energy','λ (nm)','Exit Grazing','Deviation','sin(β)');
fprintf('%s\n', repmat('-', 72, 1));
for Et = tests
    [~, it] = min(abs(Es_eV - Et));
    sin_beta_t = sin(alpha_rad_eff) - m_eff * lambdas_m(it) * g;
    fprintf('%-10d %-12.3f %-15.2f %-15.2f %-15.4f\n', Et, lambdas_m(it)*1e9, ...
        grazing_exit_deg(it), deviation_angle_deg(it), sin_beta_t);
end

% Criticals (approx)
sin_beta_crit = sin(alpha_rad_eff) - m_eff * lambdas_m * g;
idx_grazing = find(abs(sin_beta_crit + 1) < 0.01, 1);
idx_nodiff  = find(abs(sin_beta_crit - 1) < 0.01, 1);
if ~isempty(idx_grazing), fprintf('Grazing emergence (β ≈ -90°) near: %.1f eV\n', Es_eV(idx_grazing)); end
if ~isempty(idx_nodiff),  fprintf('No diffraction (|sinβ|>1) above: %.1f eV\n', Es_eV(idx_nodiff)); end

%% Check for required toolboxes
if ~exist('Blazr', 'class')
    error('Blazr toolbox not found. Please ensure it is in your MATLAB path.');
end

%% =================== Local Functions ===================
function ts = timestamp()
    % Return current time/date stamp string for filenames
    ts = datestr(now, 'yyyymmdd_HHMMSS');
end

function save_figure_safely(fig, filename)
    % Safely save a figure with error handling
    try
        saveas(fig, filename);
        fprintf('Saved figure to: %s\n', filename);
    catch ME
        warning('Failed to save figure: %s\nError: %s', filename, ME.message);
    end
end

function [x_peaks, y_peaks] = find_local_peaks(y, x, min_prominence)
    % Simple peak finder without using Signal Processing Toolbox
    % y: signal values
    % x: x-axis values (same length as y)
    % min_prominence: minimum height difference to neighbors to be considered a peak
    
    if nargin < 3
        min_prominence = 0;
    end
    
    % Find local maxima
    is_peak = false(size(y));
    for i = 2:length(y)-1
        % Check if point is larger than its neighbors
        if y(i) > y(i-1) && y(i) > y(i+1)
            % Check prominence
            left_min = min(y(1:i));
            right_min = min(y(i:end));
            prominence = min(y(i) - left_min, y(i) - right_min);
            
            if prominence >= min_prominence
                is_peak(i) = true;
            end
        end
    end
    
    % Get peak locations and values
    peak_indices = find(is_peak);
    x_peaks = x(peak_indices);
    y_peaks = y(peak_indices);
end
%% Validate input parameters
if g <= 0
    error('Line density (g) must be positive');
end

if any([theta_blaze_deg, theta_antiblaze_deg] <= 0) || ...
   any([theta_blaze_deg, theta_antiblaze_deg] >= 90)
    error('Blaze and anti-blaze angles must be between 0 and 90 degrees');
end

if grazing_angle_deg <= 0 || grazing_angle_deg >= 90
    error('Grazing angle must be between 0 and 90 degrees');
end

%% =================== Test RETICOLO/Blazr Setup ===================
try
    % Test RETICOLO basic functionality
    retio;  % Should initialize without error
    
    % Test Blazr with a single calculation
    test_lambda = lambdas_m(1);
    test_result = Blazr.efficiency_blazed(pitch_m, groove_depth_m, test_lambda, grazing_eff, material);
    fprintf('Setup test successful:\n');
    fprintf('  - RETICOLO initialized\n');
    fprintf('  - Blazr test calculation: %.4f\n', test_result);
catch ME
    error('Setup test failed: %s\nDetails: %s', ME.message, ME.getReport('basic'));
end

%% Cleanup
% Clear temporary variables
clear i ip idx* M Et sin_beta_t progress_step;
