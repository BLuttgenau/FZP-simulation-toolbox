%% Line Grating RCWA/Scalar Analysis - Transmission Mode with Multiple Thicknesses
clear; close all; clc;

%% =================== USER-DEFINED PARAMETERS ===================
% Set the diffraction order of interest here
DIFFRACTION_ORDER = 0;  % Change this to analyze different orders (-2, -1, 0, 1, 2, etc.)
fprintf('Analyzing diffraction order m = %d\n', DIFFRACTION_ORDER);

% Define multiple thicknesses to analyze [nm]
THICKNESSES_NM = [5, 10, 15, 20, 25, 30];  % Modify this array as needed
fprintf('Analyzing thicknesses: ');
fprintf('%d nm ', THICKNESSES_NM);
fprintf('\n');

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
    warning('Blazr.m not found in %s. Continuing without it.', MAIN_DIR);
else
    addpath(MAIN_DIR);
end

%% =================== Add RETICOLO to path (if available) ===================
% Add RETICOLO paths
RETICOLO_DIR = fullfile('C:/Users/BLuttgenau/Documents/MATLAB/RETICOLO/Blazed_grating_COSMIC/RETICOLO V10/reticolo_allege_v10'); % Adjust path as needed
if exist(RETICOLO_DIR, 'dir')
    RETICOLO_PATHS = {
        fullfile(RETICOLO_DIR),
        fullfile(RETICOLO_DIR), 
        fullfile(RETICOLO_DIR), 
        fullfile(RETICOLO_DIR)
    };
    
    % Add each RETICOLO path
    for p = 1:length(RETICOLO_PATHS)
        if exist(RETICOLO_PATHS{p}, 'dir')
            addpath(RETICOLO_PATHS{p});
        end
    end
    fprintf('RETICOLO paths added successfully.\n');
else
    warning('RETICOLO not found. Using simplified calculations.');
end

%% =================== Line Grating Parameters ===================
% Binary line grating parameters
pitch_nm = 100;                 % grating pitch [nm]
CD_nm = 60;                      % critical dimension (line width) [nm]

% Convert to meters for calculations
pitch_m = pitch_nm * 1e-9;      % [m]
CD_m = CD_nm * 1e-9;             % [m]

% Calculate fill factor (duty cycle)
fill_factor = CD_m / pitch_m;   % fraction of period occupied by the line

% Line density for reference
g = 1/pitch_m;                  % lines/m

fprintf('\nLine Grating parameters:\n');
fprintf('  Pitch: %.1f nm\n', pitch_nm);
fprintf('  CD (line width): %.1f nm\n', CD_nm);
fprintf('  Fill factor: %.2f\n', fill_factor);
fprintf('  Line density: %.2f lines/mm\n', g/1e3);

%% =================== Energy grid & wavelength ===================
Es_eV = linspace(100, 1000, 201);         % photon energy [eV]
lambdas_m = 1.2398e-06 ./ Es_eV;         % wavelength [m] (hc = 1239.8 eV·nm -> 1.2398e-06 eV·m)
lambdas_nm = lambdas_m * 1e9;            % wavelength [nm]

%% =================== Incidence angles for transmission ===================
% For transmission, typically use normal incidence
alpha_deg = 0;                            % normal incidence [deg]
alpha_rad = deg2rad(alpha_deg);          % [rad]

% Material - can be Au or Si or other
material = 'Au';

%% =================== Au optical constants (load, correct sign, interpolate) ===================
SAVE_DIR = OUT_DIR;  % Use the output directory we created

% Au optical constants loading
au_data_path = fullfile(DATA_DIR, 'n_au.mat');
if ~exist(au_data_path, 'file')
    warning('Required file n_au.mat not found. Using default values.');
    % Create default optical constants for Au
    n_Au_interpolated = 0.9 + 2.5i * ones(size(Es_eV));  % Simplified Au values
else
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
end

% Sample values
fprintf('\nAu optical constants (k > 0 enforced):\n');
for E = [100, 300, 500]
    [~, idx] = min(abs(Es_eV - E));
    fprintf('  E = %4d eV: n = %.5f + %.5fi\n', round(Es_eV(idx)), ...
        real(n_Au_interpolated(idx)), imag(n_Au_interpolated(idx)));
end

%% =================== Transmission angles for selected order ===================
% For transmission: sin(alpha) + sin(beta) = m * lambda / pitch
beta_selected = zeros(size(lambdas_m));
transmission_angles_deg = zeros(size(lambdas_m));
order_exists = true(size(lambdas_m));

for i = 1:numel(lambdas_m)
    sin_beta = sin(alpha_rad) + DIFFRACTION_ORDER * lambdas_m(i) / pitch_m;
    if abs(sin_beta) <= 1
        beta_selected(i) = asin(sin_beta);
        transmission_angles_deg(i) = rad2deg(beta_selected(i));
    else
        beta_selected(i) = NaN;
        transmission_angles_deg(i) = NaN;
        order_exists(i) = false;
    end
end

%% =================== Calculate efficiency for multiple thicknesses ===================
fprintf('\nCalculating transmission efficiency for %d thicknesses and %d wavelengths...\n', ...
    length(THICKNESSES_NM), numel(lambdas_m));

% Initialize efficiency arrays for all thicknesses
eta_all_thicknesses = zeros(length(THICKNESSES_NM), length(lambdas_m));
max_efficiencies = zeros(length(THICKNESSES_NM), 1);
max_eff_energies = zeros(length(THICKNESSES_NM), 1);

% Calculate for each thickness
for t_idx = 1:length(THICKNESSES_NM)
    thickness_nm = THICKNESSES_NM(t_idx);
    thickness_m = thickness_nm * 1e-9;
    
    if mod(t_idx, 1) == 0
        fprintf('  Processing thickness %d/%d: %d nm\n', t_idx, length(THICKNESSES_NM), thickness_nm);
    end
    
    for i = 1:numel(lambdas_m)
        if order_exists(i)
            % Simplified transmission calculation for line grating
            if DIFFRACTION_ORDER == 0
                % 0th order transmission
                absorption_factor = exp(-2*pi*imag(n_Au_interpolated(i))*thickness_m/lambdas_m(i));
                eta_all_thicknesses(t_idx, i) = (1-fill_factor) + fill_factor*absorption_factor;
            else
                % Higher orders - simplified sinc^2 model
                arg = pi * fill_factor * DIFFRACTION_ORDER;
                if arg ~= 0
                    eta_all_thicknesses(t_idx, i) = (sin(arg)/arg)^2 * exp(-2*pi*imag(n_Au_interpolated(i))*thickness_m/lambdas_m(i));
                else
                    eta_all_thicknesses(t_idx, i) = exp(-2*pi*imag(n_Au_interpolated(i))*thickness_m/lambdas_m(i));
                end
            end
        else
            eta_all_thicknesses(t_idx, i) = 0;
        end
    end
    
    % Find maximum efficiency for this thickness
    [max_efficiencies(t_idx), max_idx] = max(eta_all_thicknesses(t_idx, :));
    max_eff_energies(t_idx) = Es_eV(max_idx);
end

fprintf('Calculation complete!\n');

%% =================== Create comparison plots ===================
% Define colors for different thicknesses
colors = lines(length(THICKNESSES_NM));

%% Figure 1: Main comparison plots
figure('Position', [50, 50, 1400, 900]);

% (1) Efficiency vs Energy for all thicknesses
subplot(2,3,1)
hold on;
for t_idx = 1:length(THICKNESSES_NM)
    plot(Es_eV, eta_all_thicknesses(t_idx,:)*100, '-', ...
        'LineWidth', 1.5, 'Color', colors(t_idx,:), ...
        'DisplayName', sprintf('%d nm', THICKNESSES_NM(t_idx)));
end
xlabel('Photon Energy [eV]')
ylabel('Transmission [%]')
title(sprintf('Order m=%d: Thickness Comparison', DIFFRACTION_ORDER))
legend('Location', 'best')
grid on
xlim([Es_eV(1) Es_eV(end)])

% (2) Efficiency vs Wavelength for all thicknesses
subplot(2,3,2)
hold on;
for t_idx = 1:length(THICKNESSES_NM)
    plot(lambdas_nm, eta_all_thicknesses(t_idx,:)*100, '-', ...
        'LineWidth', 1.5, 'Color', colors(t_idx,:), ...
        'DisplayName', sprintf('%d nm', THICKNESSES_NM(t_idx)));
end
xlabel('Wavelength [nm]')
ylabel('Transmission [%]')
title('Transmission vs Wavelength')
legend('Location', 'best')
grid on
xlim([min(lambdas_nm) max(lambdas_nm)])

% (3) 2D color map of efficiency
subplot(2,3,3)
imagesc(Es_eV, THICKNESSES_NM, eta_all_thicknesses*100)
colorbar
xlabel('Photon Energy [eV]')
ylabel('Thickness [nm]')
title('Efficiency Map [%]')
colormap(jet)

% (4) Maximum efficiency vs thickness
subplot(2,3,4)
plot(THICKNESSES_NM, max_efficiencies*100, 'o-', 'LineWidth', 2, 'MarkerSize', 8)
xlabel('Thickness [nm]')
ylabel('Maximum Transmission [%]')
title('Peak Efficiency vs Thickness')
grid on

% (5) Energy of maximum efficiency vs thickness
subplot(2,3,5)
plot(THICKNESSES_NM, max_eff_energies, 's-', 'LineWidth', 2, 'MarkerSize', 8)
xlabel('Thickness [nm]')
ylabel('Energy at Max Efficiency [eV]')
title('Optimal Energy vs Thickness')
grid on

% (6) Grating profile comparison
subplot(2,3,6)
hold on;
% Show different thicknesses side by side
for t_idx = 1:min(3, length(THICKNESSES_NM))  % Show up to 3 thicknesses
    offset = (t_idx-1) * (pitch_nm + 20);
    thickness_nm = THICKNESSES_NM(t_idx);
    
    % Draw the line
    x_line = [0, 0, CD_nm, CD_nm] + offset;
    y_line = [0, thickness_nm, thickness_nm, 0];
    fill(x_line, y_line, colors(t_idx,:), 'EdgeColor', 'k', 'LineWidth', 1, 'FaceAlpha', 0.7);
    
    % Add label
    text(offset + pitch_nm/2, -5, sprintf('%d nm', thickness_nm), ...
        'HorizontalAlignment', 'center', 'FontWeight', 'bold');
end
xlabel('Position [nm]')
ylabel('Height [nm]')
title('Thickness Comparison')
grid on
axis equal
xlim([-10, (pitch_nm+20)*min(3, length(THICKNESSES_NM))])
ylim([-10, max(THICKNESSES_NM)+5])

sgtitle(sprintf('Line Grating: %d nm pitch, %d nm CD, Order m=%d', ...
    pitch_nm, CD_nm, DIFFRACTION_ORDER), 'FontWeight','bold');

%% Figure 2: Detailed thickness analysis
figure('Position', [100, 100, 1200, 800]);

% (1) Efficiency at specific energies
subplot(2,3,1)
test_energies = [150, 250, 350, 450];  % eV
hold on;
for e_idx = 1:length(test_energies)
    [~, energy_idx] = min(abs(Es_eV - test_energies(e_idx)));
    efficiency_at_energy = eta_all_thicknesses(:, energy_idx) * 100;
    plot(THICKNESSES_NM, efficiency_at_energy, 'o-', 'LineWidth', 1.5, ...
        'DisplayName', sprintf('%d eV', test_energies(e_idx)));
end
xlabel('Thickness [nm]')
ylabel('Transmission [%]')
title('Efficiency at Selected Energies')
legend('Location', 'best')
grid on

% (2) Absorption factor analysis
subplot(2,3,2)
hold on;
test_energy = 300;  % eV
[~, e_idx] = min(abs(Es_eV - test_energy));
absorption_factors = zeros(length(THICKNESSES_NM), 1);
for t_idx = 1:length(THICKNESSES_NM)
    thickness_m = THICKNESSES_NM(t_idx) * 1e-9;
    absorption_factors(t_idx) = exp(-2*pi*imag(n_Au_interpolated(e_idx))*thickness_m/lambdas_m(e_idx));
end
plot(THICKNESSES_NM, absorption_factors, 'r-', 'LineWidth', 2)
xlabel('Thickness [nm]')
ylabel('Transmission Factor')
title(sprintf('Au Absorption at %d eV', test_energy))
grid on

% (3) Wavelength/thickness ratio analysis
subplot(2,3,3)
[X, Y] = meshgrid(lambdas_nm, THICKNESSES_NM);
Z = Y ./ X;  % thickness/wavelength ratio
contourf(X, Y, Z, 20)
colorbar
xlabel('Wavelength [nm]')
ylabel('Thickness [nm]')
title('Thickness/Wavelength Ratio')

% (4) Efficiency difference from thinnest
subplot(2,3,4)
if length(THICKNESSES_NM) > 1
    reference_idx = 1;  % Use first (thinnest) as reference
    hold on;
    for t_idx = 2:length(THICKNESSES_NM)
        diff_efficiency = (eta_all_thicknesses(t_idx,:) - eta_all_thicknesses(reference_idx,:)) * 100;
        plot(Es_eV, diff_efficiency, '-', 'LineWidth', 1.5, ...
            'DisplayName', sprintf('%d - %d nm', THICKNESSES_NM(t_idx), THICKNESSES_NM(reference_idx)));
    end
    xlabel('Photon Energy [eV]')
    ylabel('\Delta Transmission [%]')
    title(sprintf('Change from %d nm thickness', THICKNESSES_NM(reference_idx)))
    legend('Location', 'best')
    grid on
    yline(0, 'k--', 'Alpha', 0.5);
end

% (5) Statistical analysis
subplot(2,3,5)
mean_eff = mean(eta_all_thicknesses, 2) * 100;
std_eff = std(eta_all_thicknesses, 0, 2) * 100;
errorbar(THICKNESSES_NM, mean_eff, std_eff, 'o-', 'LineWidth', 2, 'MarkerSize', 8)
xlabel('Thickness [nm]')
ylabel('Mean Transmission [%]')
title('Average Efficiency ± Std Dev')
grid on

% (6) Optimal thickness for each energy
subplot(2,3,6)
optimal_thickness = zeros(size(Es_eV));
for e_idx = 1:length(Es_eV)
    [~, max_idx] = max(eta_all_thicknesses(:, e_idx));
    optimal_thickness(e_idx) = THICKNESSES_NM(max_idx);
end
plot(Es_eV, optimal_thickness, '-', 'LineWidth', 2)
xlabel('Photon Energy [eV]')
ylabel('Optimal Thickness [nm]')
title('Best Thickness for Each Energy')
grid on
ylim([min(THICKNESSES_NM)-2, max(THICKNESSES_NM)+2])

sgtitle(sprintf('Thickness Analysis for Order m=%d', DIFFRACTION_ORDER), 'FontWeight','bold');

%% Figure 3: 3D visualization
figure('Position', [200, 200, 1000, 400]);

% 3D surface plot
subplot(1,2,1)
surf(Es_eV, THICKNESSES_NM, eta_all_thicknesses*100, 'EdgeColor', 'none')
xlabel('Photon Energy [eV]')
ylabel('Thickness [nm]')
zlabel('Transmission [%]')
title('3D Efficiency Surface')
colorbar
view(45, 30)
colormap(jet)

% Contour plot
subplot(1,2,2)
contourf(Es_eV, THICKNESSES_NM, eta_all_thicknesses*100, 20)
xlabel('Photon Energy [eV]')
ylabel('Thickness [nm]')
title('Efficiency Contours [%]')
colorbar
hold on;
% Mark maximum points
for t_idx = 1:length(THICKNESSES_NM)
    plot(max_eff_energies(t_idx), THICKNESSES_NM(t_idx), 'r*', 'MarkerSize', 10);
end

sgtitle('3D Efficiency Visualization', 'FontWeight', 'bold');

%% =================== Angular Analysis for Selected Order ===================
% After Figure 3, add this new section:

%% Figure 4: Angular dependence analysis
fprintf('\nCalculating angular dependence for order m=%d...\n', DIFFRACTION_ORDER);

% Define range of incidence angles
incident_angles_deg = 0:0.5:25;  % From normal to 25 degrees
n_angles = length(incident_angles_deg);

% Select a few representative thicknesses for angular analysis
if length(THICKNESSES_NM) <= 3
    thickness_indices = 1:length(THICKNESSES_NM);
else
    thickness_indices = round(linspace(1, length(THICKNESSES_NM), 3));
end
selected_thicknesses = THICKNESSES_NM(thickness_indices);

% Initialize efficiency array for angular analysis
eta_angular = zeros(length(selected_thicknesses), n_angles, length(lambdas_m));

% Calculate efficiency for each angle and thickness
for t_idx = 1:length(selected_thicknesses)
    thickness_nm = selected_thicknesses(t_idx);
    thickness_m = thickness_nm * 1e-9;
    
    fprintf('  Processing angular dependence for %d nm thickness...\n', thickness_nm);
    
    for a_idx = 1:n_angles
        alpha_current = deg2rad(incident_angles_deg(a_idx));
        
        for i = 1:numel(lambdas_m)
            % Check if diffraction order exists for this angle and wavelength
            sin_beta = sin(alpha_current) + DIFFRACTION_ORDER * lambdas_m(i) / pitch_m;
            
            if abs(sin_beta) <= 1
                % Order exists - calculate efficiency
                % Account for oblique incidence in the efficiency calculation
                cos_factor = cos(alpha_current);  % Projection factor for incident beam
                
                if DIFFRACTION_ORDER == 0
                    % 0th order transmission with angular correction
                    absorption_factor = exp(-2*pi*imag(n_Au_interpolated(i))*thickness_m/(lambdas_m(i)*cos_factor));
                    eta_angular(t_idx, a_idx, i) = ((1-fill_factor) + fill_factor*absorption_factor) * cos_factor;
                else
                    % Higher orders with angular correction
                    arg = pi * fill_factor * DIFFRACTION_ORDER;
                    if arg ~= 0
                        base_eff = (sin(arg)/arg)^2 * exp(-2*pi*imag(n_Au_interpolated(i))*thickness_m/(lambdas_m(i)*cos_factor));
                    else
                        base_eff = exp(-2*pi*imag(n_Au_interpolated(i))*thickness_m/(lambdas_m(i)*cos_factor));
                    end
                    % Apply angular efficiency factor
                    eta_angular(t_idx, a_idx, i) = base_eff * cos_factor;
                end
            else
                eta_angular(t_idx, a_idx, i) = 0;  % Order doesn't exist
            end
        end
    end
end

% Create angular dependence figure
figure('Position', [250, 150, 1400, 900]);

% Define colors for different thicknesses
colors_angular = lines(length(selected_thicknesses));

% (1) Efficiency vs angle for selected energies
subplot(2,3,1)
test_energies_angular = [200, 400, 600];  % Representative energies
hold on;
for e_idx = 1:length(test_energies_angular)
    [~, energy_idx] = min(abs(Es_eV - test_energies_angular(e_idx)));
    
    % Plot for middle thickness
    mid_thick_idx = ceil(length(selected_thicknesses)/2);
    plot(incident_angles_deg, squeeze(eta_angular(mid_thick_idx, :, energy_idx))*100, '-', ...
        'LineWidth', 2, 'DisplayName', sprintf('%d eV', test_energies_angular(e_idx)));
end
xlabel('Incident Angle [deg]')
ylabel('Transmission [%]')
title(sprintf('Order m=%d: Angular Dependence (%d nm)', DIFFRACTION_ORDER, selected_thicknesses(mid_thick_idx)))
legend('Location', 'best')
grid on
xlim([0 25])

% (2) Efficiency vs angle for different thicknesses (at optimal energy)
subplot(2,3,2)
hold on;
% Use the optimal energy for the middle thickness
[~, opt_energy_idx] = max(eta_all_thicknesses(thickness_indices(ceil(length(thickness_indices)/2)), :));

for t_idx = 1:length(selected_thicknesses)
    plot(incident_angles_deg, squeeze(eta_angular(t_idx, :, opt_energy_idx))*100, '-', ...
        'LineWidth', 2, 'Color', colors_angular(t_idx,:), ...
        'DisplayName', sprintf('%d nm', selected_thicknesses(t_idx)));
end
xlabel('Incident Angle [deg]')
ylabel('Transmission [%]')
title(sprintf('Thickness Comparison at %.1f eV', Es_eV(opt_energy_idx)))
legend('Location', 'best')
grid on
xlim([0 25])

% (3) 2D color map: angle vs energy for middle thickness
subplot(2,3,3)
mid_thick_idx = ceil(length(selected_thicknesses)/2);
imagesc(Es_eV, incident_angles_deg, squeeze(eta_angular(mid_thick_idx, :, :))*100)
colorbar
xlabel('Photon Energy [eV]')
ylabel('Incident Angle [deg]')
title(sprintf('Efficiency Map [%%] - %d nm', selected_thicknesses(mid_thick_idx)))
colormap(jet)

% (4) Angular bandwidth analysis
subplot(2,3,4)
hold on;
% Calculate FWHM or efficiency drop vs angle
threshold = 0.5;  % 50% of peak efficiency
angular_bandwidth = zeros(length(selected_thicknesses), 1);

for t_idx = 1:length(selected_thicknesses)
    % Find peak efficiency at normal incidence
    peak_eff = eta_angular(t_idx, 1, opt_energy_idx);
    threshold_eff = threshold * peak_eff;
    
    % Find angle where efficiency drops below threshold
    eff_vs_angle = squeeze(eta_angular(t_idx, :, opt_energy_idx));
    below_threshold = find(eff_vs_angle < threshold_eff, 1);
    
    if ~isempty(below_threshold)
        angular_bandwidth(t_idx) = incident_angles_deg(below_threshold);
    else
        angular_bandwidth(t_idx) = 25;  % Max angle if threshold not reached
    end
end

bar(1:length(selected_thicknesses), angular_bandwidth, 'FaceColor', [0.3 0.6 0.9])
set(gca, 'XTick', 1:length(selected_thicknesses))
set(gca, 'XTickLabel', arrayfun(@(x) sprintf('%d nm', x), selected_thicknesses, 'UniformOutput', false))
ylabel('Angular Bandwidth [deg]')
title(sprintf('50%% Efficiency Angle at %.1f eV', Es_eV(opt_energy_idx)))
grid on

% (5) Normalized efficiency vs angle
subplot(2,3,5)
hold on;
for t_idx = 1:length(selected_thicknesses)
    % Normalize to efficiency at normal incidence
    eff_normalized = squeeze(eta_angular(t_idx, :, opt_energy_idx)) / eta_angular(t_idx, 1, opt_energy_idx);
    plot(incident_angles_deg, eff_normalized, '-', 'LineWidth', 2, ...
        'Color', colors_angular(t_idx,:), ...
        'DisplayName', sprintf('%d nm', selected_thicknesses(t_idx)));
end
xlabel('Incident Angle [deg]')
ylabel('Normalized Transmission')
title('Angular Response (Normalized)')
legend('Location', 'best')
grid on
xlim([0 25])
ylim([0 1.1])
yline(0.5, 'k--', 'Alpha', 0.5, 'DisplayName', '50% Level');

% (6) Diffraction angle vs incident angle
subplot(2,3,6)
hold on;
% Show how the diffraction angle changes with incident angle for different wavelengths
test_wavelengths_nm = [2, 4, 6, 8, 10];  % nm
for w_idx = 1:length(test_wavelengths_nm)
    lambda_test = test_wavelengths_nm(w_idx) * 1e-9;
    diffraction_angles = zeros(size(incident_angles_deg));
    
    for a_idx = 1:n_angles
        alpha_current = deg2rad(incident_angles_deg(a_idx));
        sin_beta = sin(alpha_current) + DIFFRACTION_ORDER * lambda_test / pitch_m;
        
        if abs(sin_beta) <= 1
            diffraction_angles(a_idx) = rad2deg(asin(sin_beta));
        else
            diffraction_angles(a_idx) = NaN;
        end
    end
    
    plot(incident_angles_deg, diffraction_angles, '-', 'LineWidth', 1.5, ...
        'DisplayName', sprintf('%.1f nm', test_wavelengths_nm(w_idx)));
end
xlabel('Incident Angle [deg]')
ylabel('Transmission Angle [deg]')
title(sprintf('Diffraction Angles for Order m=%d', DIFFRACTION_ORDER))
legend('Location', 'best')
grid on
xlim([0 25])

sgtitle(sprintf('Angular Dependence Analysis - Order m=%d, Pitch=%d nm, CD=%d nm', ...
    DIFFRACTION_ORDER, pitch_nm, CD_nm), 'FontWeight', 'bold');

% Print angular analysis summary
fprintf('\n=== ANGULAR ANALYSIS SUMMARY ===\n');
fprintf('Order m=%d at %.1f eV (%.2f nm)\n\n', DIFFRACTION_ORDER, ...
    Es_eV(opt_energy_idx), lambdas_nm(opt_energy_idx));

fprintf('%-12s %-20s %-20s\n', 'Thickness', 'Eff at 0° [%]', 'Eff at 25° [%]');
fprintf('%s\n', repmat('-', 55, 1));

for t_idx = 1:length(selected_thicknesses)
    eff_0deg = eta_angular(t_idx, 1, opt_energy_idx) * 100;
    eff_25deg = eta_angular(t_idx, end, opt_energy_idx) * 100;
    fprintf('%-12d %-20.2f %-20.2f\n', selected_thicknesses(t_idx), eff_0deg, eff_25deg);
end

% Calculate average angular sensitivity
avg_angular_drop = zeros(length(selected_thicknesses), 1);
for t_idx = 1:length(selected_thicknesses)
    eff_curve = squeeze(eta_angular(t_idx, :, opt_energy_idx));
    avg_angular_drop(t_idx) = (eff_curve(1) - eff_curve(end)) / eff_curve(1) * 100;
end
fprintf('\nAverage efficiency drop from 0° to 25°: %.1f%%\n', mean(avg_angular_drop));

%% =================== Summary Statistics ===================
fprintf('\n=== THICKNESS COMPARISON SUMMARY ===\n');
fprintf('Grating: %d nm pitch, %d nm CD, Order m=%d\n\n', pitch_nm, CD_nm, DIFFRACTION_ORDER);

fprintf('%-12s %-15s %-15s %-15s\n', 'Thickness', 'Max Eff [%]', 'Energy [eV]', 'Wavelength [nm]');
fprintf('%s\n', repmat('-', 60, 1));

for t_idx = 1:length(THICKNESSES_NM)
    fprintf('%-12d %-15.2f %-15.1f %-15.2f\n', ...
        THICKNESSES_NM(t_idx), ...
        max_efficiencies(t_idx)*100, ...
        max_eff_energies(t_idx), ...
        1239.84/max_eff_energies(t_idx));
end

% Find overall optimal thickness
[overall_max, optimal_idx] = max(max_efficiencies);
fprintf('\nOptimal thickness: %d nm with %.2f%% maximum efficiency at %.1f eV\n', ...
    THICKNESSES_NM(optimal_idx), overall_max*100, max_eff_energies(optimal_idx));

% Calculate thickness sensitivity
if length(THICKNESSES_NM) > 1
    thickness_step = mean(diff(THICKNESSES_NM));
    eff_gradient = gradient(max_efficiencies) / thickness_step * 100;  % %/nm
    [max_gradient, max_grad_idx] = max(abs(eff_gradient));
    fprintf('Maximum sensitivity: %.3f %%/nm near %d nm thickness\n', ...
        max_gradient, THICKNESSES_NM(max_grad_idx));
end



%% =================== Export results to file ===================
% Save results to CSV file
output_filename = fullfile(OUT_DIR, sprintf('thickness_comparison_m%d.csv', DIFFRACTION_ORDER));
fid = fopen(output_filename, 'w');
fprintf(fid, 'Thickness_nm,Max_Efficiency_percent,Energy_at_Max_eV,Wavelength_at_Max_nm\n');
for t_idx = 1:length(THICKNESSES_NM)
    fprintf(fid, '%d,%.4f,%.2f,%.2f\n', ...
        THICKNESSES_NM(t_idx), ...
        max_efficiencies(t_idx)*100, ...
        max_eff_energies(t_idx), ...
        1239.84/max_eff_energies(t_idx));
end
fclose(fid);
fprintf('\nResults saved to: %s\n', output_filename);

%% =================== Local Functions ===================
function ts = timestamp()
    % Return current time/date stamp string for filenames
    ts = datestr(now, 'yyyymmdd_HHMMSS');
end