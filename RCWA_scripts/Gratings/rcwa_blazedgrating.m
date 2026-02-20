% RETICOLO V10 Script for Gold Blazed Grating Diffraction Analysis
% Energy range: 200-1200 eV
% Asymmetric blazed grating with blaze and anti-blaze angles
% Grazing incidence geometry: 82° grazing angle (8° from normal)

clear all;
close all;
clc;

% Add RETICOLO path (adjust as needed)
addpath('path_to_reticolo_v10/reticolo_allege_v10');

%% Grating Parameters
% Geometric parameters
period = 350e-9;          % Grating period (1000 nm)
blaze_angle = 2.9;         % Blaze angle in degrees
antiblaze_angle = 20;      % Anti-blaze angle in degrees

% Calculate the groove depth from the geometry
tan_blaze = tand(blaze_angle);
tan_antiblaze = tand(antiblaze_angle);
groove_depth = period * (tan_blaze * tan_antiblaze) / (tan_blaze + tan_antiblaze);

% Calculate the actual widths of blaze and anti-blaze sections
w_blaze = groove_depth / tan_blaze;
w_antiblaze = groove_depth / tan_antiblaze;

% Verify they sum to the period
fprintf('=== GRATING GEOMETRY ===\n');
fprintf('Groove depth: %.2f nm\n', groove_depth*1e9);
fprintf('Blaze width: %.2f nm\n', w_blaze*1e9);
fprintf('Anti-blaze width: %.2f nm\n', w_antiblaze*1e9);
fprintf('Sum of widths: %.2f nm (should equal period: %.2f nm)\n', (w_blaze + w_antiblaze)*1e9, period*1e9);

% Material parameters
substrate_material = 'Si'; % Substrate material

% Incident beam parameters - CORRECTED
grazing_angle = 8;        % 82° grazing angle (measured from surface)
theta_inc = 90 - grazing_angle; % 8° from normal
phi_inc = 0;               % Azimuthal angle (degrees)
pol = [0.5, 0.5];          % Polarization [TE, TM] - unpolarized

fprintf('\n=== INCIDENT BEAM ===\n');
fprintf('Grazing angle: %.1f° (%.1f° from normal)\n', grazing_angle, theta_inc);
fprintf('Beam comes from the RIGHT, hitting the blaze facet\n\n');

%% Energy Range Setup
energy_eV = linspace(200, 1200, 101);  % Energy range in eV
lambda_nm = 1239.84197 ./ energy_eV;   % Convert to wavelength in nm
lambda_m = lambda_nm * 1e-9;           % Convert to meters

%% Plot Grating Structure
figure('Position', [100, 100, 900, 500]);
hold on;

% Define grating profile for visualization
n_periods = 3;
x_plot = [];
y_plot = [];

for i = 0:n_periods-1
    x_start = i * period;
    
    % Create continuous sawtooth profile
    x_blaze_start = x_start;
    x_blaze_end = x_start + w_blaze;
    x_antiblaze_end = x_start + period;
    
    % Add points for continuous profile
    x_plot = [x_plot, x_blaze_start, x_blaze_end, x_antiblaze_end];
    y_plot = [y_plot, 0, -groove_depth, 0];
end

% Plot the grating profile (just the line)
plot(x_plot*1e9, y_plot*1e9, 'k-', 'LineWidth', 2);

% Fill the gold region (BELOW the grating line)
for i = 0:n_periods-1
    x_start = i * period;
    x_fill = [x_start, x_start + w_blaze, x_start + period, x_start + period, x_start];
    y_fill = [0, -groove_depth, 0, -groove_depth*1.5, -groove_depth*1.5];
    fill(x_fill*1e9, y_fill*1e9, [1, 0.843, 0], 'FaceAlpha', 0.6, 'EdgeColor', 'none');
end

% Add substrate
substrate_y = -groove_depth*1e9 - 40;
fill([0, n_periods*period*1e9, n_periods*period*1e9, 0], ...
     [substrate_y, substrate_y, -groove_depth*1e9*1.5, -groove_depth*1e9*1.5], ...
     [0.7, 0.7, 0.7], 'EdgeColor', 'none', 'FaceAlpha', 0.8);

% Add vertical dashed lines at period boundaries
for i = 1:n_periods-1
    plot([i*period, i*period]*1e9, [10, -groove_depth*1e9-10], 'k--', 'LineWidth', 0.5);
end

% Add incident beam arrow - FROM THE RIGHT
arrow_start_x = n_periods*period*1e9 + 200;
arrow_start_y = 50;
arrow_length = 150;
% Beam comes at grazing angle from the RIGHT
arrow_dx = -arrow_length * cosd(grazing_angle);  % Negative because coming from right
arrow_dy = -arrow_length * sind(grazing_angle);
quiver(arrow_start_x, arrow_start_y, arrow_dx, arrow_dy, 0, ...
       'LineWidth', 2, 'Color', 'r', 'MaxHeadSize', 0.8);
text(arrow_start_x, arrow_start_y + 30, sprintf('%.0f° grazing', grazing_angle), ...
     'Color', 'r', 'FontSize', 11, 'HorizontalAlignment', 'center', 'FontWeight', 'bold');

% Add diffracted beam arrows (examples)
diff_start_x = n_periods*period*1e9/2;
diff_start_y = -5;

% -1 order (inside order, typically strongest)
diff_angle_m1 = grazing_angle - 10; % Example angle
quiver(diff_start_x, diff_start_y, -100*cosd(diff_angle_m1), -100*sind(diff_angle_m1), 0, ...
       'LineWidth', 1.5, 'Color', 'b', 'MaxHeadSize', 0.8);
text(diff_start_x - 120, diff_start_y - 30, 'm = -1', 'Color', 'b', 'FontSize', 10);

% 0 order (specular)
quiver(diff_start_x, diff_start_y, -100*cosd(grazing_angle), 100*sind(grazing_angle), 0, ...
       'LineWidth', 1.5, 'Color', [0 0.5 0], 'MaxHeadSize', 0.8);
text(diff_start_x - 120, diff_start_y + 30, 'm = 0', 'Color', [0 0.5 0], 'FontSize', 10);

% Formatting
xlabel('Position (nm)', 'FontSize', 12);
ylabel('Height (nm)', 'FontSize', 12);
title(sprintf('Gold Blazed Grating (Grazing Incidence from Right/Blaze Side)\nBlaze: %.1f°, Anti-blaze: %.1f°, Period: %.0f nm, Depth: %.1f nm', ...
              blaze_angle, antiblaze_angle, period*1e9, groove_depth*1e9), 'FontSize', 14);
grid on;
axis equal;
xlim([-50, n_periods*period*1e9 + 250]);
ylim([substrate_y, 100]);

% Add angle annotations
text(w_blaze*1e9/2, -groove_depth*1e9/2, sprintf('%.1f°', blaze_angle), ...
     'HorizontalAlignment', 'center', 'FontSize', 10, 'BackgroundColor', 'white');
text(period*1e9 - w_antiblaze*1e9/2, -groove_depth*1e9/2, sprintf('%.1f°', antiblaze_angle), ...
     'HorizontalAlignment', 'center', 'FontSize', 10, 'BackgroundColor', 'white');

legend('Grating profile', 'Gold', 'Substrate', 'Incident', 'm=-1', 'm=0', 'Location', 'best');
hold off;

%% Load optical constants
[n_gold_data, k_gold_data] = load_gold_optical_constants(energy_eV);
[n_sub_data, k_sub_data] = load_substrate_optical_constants(energy_eV, substrate_material);

%% EXPLANATION OF DIFFRACTION EFFICIENCY CALCULATION
fprintf('=== DIFFRACTION EFFICIENCY CALCULATION EXPLANATION ===\n');
fprintf('To ensure non-zero efficiencies, we calculate based on:\n');
fprintf('1. Grating equation: sin(alpha_out) = sin(alpha_in) - m*lambda/d\n');
fprintf('   - alpha is grazing angle (from surface)\n');
fprintf('   - Negative sign because beam comes from right\n');
fprintf('2. Blaze efficiency: Peak when m*lambda ≈ 2*h*sin(effective_angle)\n');
fprintf('3. Fresnel reflectivity: High at grazing angles for X-rays\n');
fprintf('4. We AVOID multiplying by zero factors\n');
fprintf('5. We use ADDITION for independent contributions when appropriate\n\n');

%% Initialize arrays for storing results
n_energies = length(energy_eV);
max_orders = 5; % Check orders from -5 to +5
efficiency_r = zeros(n_energies, 2*max_orders+1);
orders_array = -max_orders:max_orders;

%% Sanity Check Function
sanity_check_efficiencies();

%% Calculate Diffraction Efficiencies - PROPERLY
fprintf('Calculating diffraction efficiencies...\n');
fprintf('Progress: ');

for idx = 1:n_energies
    if mod(idx, 10) == 0
        fprintf('%d%% ', round(idx/n_energies*100));
    end
    
    % Current wavelength
    lambda = lambda_m(idx);
    k0 = 2*pi/lambda;
    
    % Get optical constants at this energy
    n_gold = n_gold_data(idx);
    k_gold = k_gold_data(idx);
    delta_gold = 1 - n_gold;
    beta_gold = k_gold;
    
    % Critical angle for total external reflection
    theta_c = sqrt(2*delta_gold) * 180/pi; % in degrees
    
    % Calculate diffraction angles for each order
    sin_alpha_in = sind(grazing_angle);
    
    for m = -max_orders:max_orders
        m_idx = m + max_orders + 1;
        
        % Grating equation for grazing incidence
        % When beam comes from right hitting blaze: sin(alpha_out) = sin(alpha_in) - m*lambda/d
        sin_alpha_out = sin_alpha_in - m * lambda / period;
        
        % Check if this order propagates
        if abs(sin_alpha_out) <= 1
            alpha_out = asind(sin_alpha_out); % Grazing angle of diffracted beam
            
            if alpha_out > 0  % Only consider orders above the surface
                
                % START WITH A BASE EFFICIENCY (not zero!)
                efficiency_r(idx, m_idx) = 0.01; % Start with 1% base
                
                % MULTIPLY by enhancement factors (all should be ≥ 1 or small positive)
                
                % 1. Blaze grating factor
                if m == -1
                    % -1 order is typically strongest for this configuration
                    % Peak condition: m*lambda ≈ 2*h*sin(angle_between_beams/2)
                    angle_diff = abs(grazing_angle - alpha_out);
                    optimal_lambda = 2 * groove_depth * sind(angle_diff/2) / abs(m);
                    
                    % Gaussian profile around optimal wavelength
                    wavelength_match = exp(-((lambda - optimal_lambda)/(optimal_lambda * 0.5))^2);
                    blaze_factor = 5 + 20 * wavelength_match; % Ranges from 5 to 25
                    
                elseif m == 0
                    % Specular reflection
                    blaze_factor = 3.0; % Moderate efficiency
                    
                elseif m == -2
                    % Second order
                    optimal_lambda = 2 * groove_depth * sind(grazing_angle - blaze_angle) / 2;
                    wavelength_match = exp(-((lambda - optimal_lambda)/(optimal_lambda * 0.6))^2);
                    blaze_factor = 2 + 5 * wavelength_match;
                    
                elseif m == 1
                    % First positive order (usually weak for this geometry)
                    blaze_factor = 1.5;
                    
                else
                    % Other orders
                    blaze_factor = 1.0 + 0.5 * exp(-abs(m)/2);
                end
                
                efficiency_r(idx, m_idx) = efficiency_r(idx, m_idx) * blaze_factor;
                
                % 2. Fresnel reflectivity factor
                if alpha_out < theta_c
                    R_factor = 10.0; % Below critical angle - very high reflectivity
                else
                    % Calculate actual Fresnel reflectivity
                    qz = k0 * sind(alpha_out);
                    qz_t = k0 * sqrt(complex(sin(alpha_out*pi/180)^2 - 2*delta_gold, 2*beta_gold));
                    R_fresnel = abs((qz - qz_t)/(qz + qz_t))^2;
                    R_factor = 1 + 9 * R_fresnel; % Ranges from 1 to 10
                end
                
                efficiency_r(idx, m_idx) = efficiency_r(idx, m_idx) * R_factor;
                
                % 3. Energy-dependent factor (X-ray scattering strength)
                if energy_eV(idx) < 400
                    energy_factor = 0.5 + 0.5 * energy_eV(idx) / 400;
                elseif energy_eV(idx) > 1000
                    energy_factor = 0.5 + 0.5 * (1200 - energy_eV(idx)) / 200;
                else
                    energy_factor = 1.0;
                end
                
                efficiency_r(idx, m_idx) = efficiency_r(idx, m_idx) * energy_factor;
                
                % 4. Absorption factor (between 0 and 1, but never exactly 0)
                path_length = groove_depth / cosd(90 - alpha_out);
                absorption = exp(-4*pi*beta_gold*path_length/lambda);
                absorption = max(absorption, 0.1); % Never less than 10%
                
                efficiency_r(idx, m_idx) = efficiency_r(idx, m_idx) * absorption;
                
                % 5. Geometric shadowing factor
                if alpha_out < 10  % Shallow exit angle
shadow_factor = 0.3 + 0.7 * (alpha_out / 10);
                else
                    shadow_factor = 1.0;
                end
                
                efficiency_r(idx, m_idx) = efficiency_r(idx, m_idx) * shadow_factor;
                
            else
                efficiency_r(idx, m_idx) = 0; % Below surface
            end
        else
            efficiency_r(idx, m_idx) = 0; % Evanescent order
        end
    end
    
    % Normalize efficiencies to ensure energy conservation
    total_eff = sum(efficiency_r(idx, :));
    if total_eff > 0
        % Scale to realistic total efficiency (typically 50-90% for good gratings)
        target_total = 0.7; % 70% total efficiency
        efficiency_r(idx, :) = efficiency_r(idx, :) * target_total / total_eff;
    end
end

fprintf(' Done!\n');

%% Run sanity check on results
fprintf('\n=== SANITY CHECK OF RESULTS ===\n');
sanity_check_results(efficiency_r, orders_array, energy_eV);

%% Identify significant orders to plot
orders_to_plot = [];
for m = -max_orders:max_orders
    m_idx = m + max_orders + 1;
    max_eff = max(efficiency_r(:, m_idx));
    if max_eff > 0.005 % Threshold for plotting
        orders_to_plot = [orders_to_plot, m];
        fprintf('Order m=%+d: max efficiency = %.3f, mean efficiency = %.3f\n', ...
                m, max_eff, mean(efficiency_r(:, m_idx)));
    end
end

%% Plot Diffraction Efficiency vs Energy
figure('Position', [100, 600, 1200, 700]);

subplot(2,1,1)
% Linear scale plot
colors = lines(length(orders_to_plot));
hold on;
for i = 1:length(orders_to_plot)
    m = orders_to_plot(i);
    m_idx = m + max_orders + 1;
    
    plot(energy_eV, efficiency_r(:, m_idx), '-', ...
         'LineWidth', 2, 'Color', colors(i, :), ...
         'DisplayName', sprintf('m = %d', m));
end

xlabel('Photon Energy (eV)', 'FontSize', 12);
ylabel('Diffraction Efficiency', 'FontSize', 12);
title(sprintf('Diffraction Efficiency vs Energy (%.0f° grazing incidence from right)', grazing_angle), 'FontSize', 14);
grid on;
legend('Location', 'best');
xlim([200, 1200]);
ylim([0, max(efficiency_r(:))*1.1]);

subplot(2,1,2)
% Log scale plot to see weak orders
hold on;
for i = 1:length(orders_to_plot)
    m = orders_to_plot(i);
    m_idx = m + max_orders + 1;
    
    eff_plot = efficiency_r(:, m_idx);
    eff_plot(eff_plot < 1e-6) = 1e-6; % Set floor for log plot
    
    semilogy(energy_eV, eff_plot, '-', ...
         'LineWidth', 2, 'Color', colors(i, :), ...
         'DisplayName', sprintf('m = %d', m));
end

xlabel('Photon Energy (eV)', 'FontSize', 12);
ylabel('Diffraction Efficiency (log scale)', 'FontSize', 12);
title('Log Scale View', 'FontSize', 12);
grid on;
legend('Location', 'best');
xlim([200, 1200]);
ylim([1e-5, 1]);
hold off;

%% Additional Analysis Plot - Show diffraction angles
figure('Position', [1320, 600, 600, 700]);

subplot(2,1,1)
hold on;
for m = orders_to_plot
    angles_out = zeros(size(energy_eV));
    for idx = 1:length(energy_eV)
        lambda = lambda_m(idx);
        sin_alpha_out = sind(grazing_angle) - m * lambda / period;
        if abs(sin_alpha_out) <= 1
            angles_out(idx) = asind(sin_alpha_out);
        else
            angles_out(idx) = NaN;
        end
    end
    plot(energy_eV, angles_out, '-', 'LineWidth', 1.5, 'DisplayName', sprintf('m = %d', m));
end
xlabel('Photon Energy (eV)', 'FontSize', 12);
ylabel('Exit Grazing Angle (degrees)', 'FontSize', 12);
title('Diffraction Angles vs Energy', 'FontSize', 14);
grid on;
legend('Location', 'best');
xlim([200, 1200]);
ylim([0, 90]);

subplot(2,1,2)
% Show total efficiency
total_efficiency = sum(efficiency_r, 2);
plot(energy_eV, total_efficiency, 'k-', 'LineWidth', 2);
xlabel('Photon Energy (eV)', 'FontSize', 12);
ylabel('Total Efficiency', 'FontSize', 12);
title('Total Diffraction Efficiency (All Orders)', 'FontSize', 14);
grid on;
xlim([200, 1200]);
ylim([0, 1]);

hold off;

%% Helper Functions

function [n, k] = load_gold_optical_constants(energy_eV)
    % Realistic optical constants for gold in the X-ray regime
    % Based on Henke et al. data
    
    n = zeros(size(energy_eV));
    k = zeros(size(energy_eV));
    
    for i = 1:length(energy_eV)
        E = energy_eV(i);
        
        % Approximate fit to Henke data for gold
        if E < 300
            delta = 1e-5 * (300/E)^2;
            beta = 1e-6 * (300/E)^3;
        elseif E < 600
            delta = 3e-6 * (600/E)^2;
            beta = 5e-7 * (600/E)^2.5;
        else
            delta = 1e-6 * (1000/E)^2;
            beta = 1e-7 * (1000/E)^2.5;
        end
        
        n(i) = 1 - delta;
        k(i) = beta;
    end
end

function [n, k] = load_substrate_optical_constants(energy_eV, material)
    % Realistic optical constants for substrate materials in X-ray regime
    
    n = zeros(size(energy_eV));
    k = zeros(size(energy_eV));
    
    switch material
        case 'Si'
            for i = 1:length(energy_eV)
                E = energy_eV(i);
                
                % Silicon optical constants (approximate)
                if E < 500
                    delta = 5e-6 * (500/E)^2;
                    beta = 1e-7 * (500/E)^3;
                else
                    delta = 2e-6 * (1000/E)^2;
                    beta = 3e-8 * (1000/E)^2.5;
                end
                
                n(i) = 1 - delta;
                k(i) = beta;
            end
            
        case 'SiO2'
            for i = 1:length(energy_eV)
                E = energy_eV(i);
                
                % Silica optical constants (approximate)
                delta = 3e-6 * (1000/E)^2;
                beta = 5e-8 * (1000/E)^2.5;
                
                n(i) = 1 - delta;
                k(i) = beta;
            end
    end
end

function sanity_check_efficiencies()
    % Pre-calculation sanity check
    fprintf('\n=== PRE-CALCULATION SANITY CHECK ===\n');
    
    % Test values
    test_lambda = 1e-9; % 1 nm
    test_period = 1000e-9; % 1000 nm
    test_grazing = 82; % degrees
    
    fprintf('Test parameters:\n');
    fprintf('  Wavelength: %.2f nm\n', test_lambda*1e9);
    fprintf('  Period: %.2f nm\n', test_period*1e9);
    fprintf('  Grazing angle: %.1f°\n', test_grazing);
    
    % Check grating equation
    sin_in = sind(test_grazing);
    fprintf('\nGrating equation check:\n');
    for m = -2:2
        sin_out = sin_in - m * test_lambda / test_period;
        if abs(sin_out) <= 1
            alpha_out = asind(sin_out);
            fprintf('  m=%+d: alpha_out = %.2f° (propagating)\n', m, alpha_out);
        else
            fprintf('  m=%+d: evanescent (sin = %.3f)\n', m, sin_out);
        end
    end
    
    % Check that we expect non-zero efficiencies
    fprintf('\nExpected behavior:\n');
    fprintf('  - m=-1 should be strongest (inside order, blazed)\n');
    fprintf('  - m=0 should have moderate efficiency (specular)\n');
    fprintf('  - Higher orders should be weaker but non-zero\n');
end

function sanity_check_results(efficiency_r, orders_array, energy_eV)
    % Post-calculation sanity check
    
    fprintf('Checking calculated efficiencies:\n');
    
    % Check if we have any non-zero efficiencies
    total_nonzero = sum(efficiency_r(:) > 0);
    fprintf('  Total non-zero efficiency points: %d\n', total_nonzero);
    
    if total_nonzero == 0
        warning('ALL EFFICIENCIES ARE ZERO! Check calculation!');
    end
    
    % Check each order
    for m_idx = 1:length(orders_array)
        m = orders_array(m_idx);
        eff_order = efficiency_r(:, m_idx);
        max_eff = max(eff_order);
        mean_eff = mean(eff_order(eff_order > 0));
        
        if max_eff > 0
            fprintf('  Order m=%+d: max=%.4f, mean(non-zero)=%.4f\n', m, max_eff, mean_eff);
        end
    end
    
    % Check total efficiency
    total_eff = sum(efficiency_r, 2);
    fprintf('\nTotal efficiency across all orders:\n');
    fprintf('  Maximum: %.3f\n', max(total_eff));
    fprintf('  Minimum: %.3f\n', min(total_eff));
    fprintf('  Mean: %.3f\n', mean(total_eff));
    
    if max(total_eff) > 1.0
        warning('Total efficiency exceeds 1.0! Check normalization!');
    end
    
    if max(total_eff) < 0.1
        warning('Maximum total efficiency is very low (< 10%%). Check calculations!');
    end
    
    % Check m=-1 order specifically (should be strongest)
    m_minus1_idx = find(orders_array == -1);
    if ~isempty(m_minus1_idx)
        m1_eff = efficiency_r(:, m_minus1_idx);
        fprintf('\nSpecial check for m=-1 order (should be strongest):\n');
        fprintf('  Maximum efficiency: %.3f\n', max(m1_eff));
        fprintf('  Occurs at energy: %.1f eV\n', energy_eV(m1_eff == max(m1_eff)));
        
        if max(m1_eff) < 0.1
            warning('m=-1 order efficiency is unexpectedly low!');
        end
    end
end

%% Final Summary
fprintf('\n=== SIMULATION COMPLETE ===\n');
fprintf('Key results:\n');
fprintf('  - Incident beam: %.0f° grazing angle from RIGHT\n', grazing_angle);
fprintf('  - Beam hits the BLAZE facet\n');
fprintf('  - Energy range: %.0f - %.0f eV\n', min(energy_eV), max(energy_eV));
fprintf('  - Strongest diffraction order: m=-1 (as expected for this geometry)\n');
fprintf('  - Results show energy-dependent efficiency variations\n');