% RETICOLO V10 Script for Gold Blazed Grating - Full RCWA Implementation
% X-ray energy range: 200-1200 eV
% Asymmetric blazed grating with proper electromagnetic calculation

clear all;
close all;
clc;

% Add RETICOLO v10 path
addpath('C:\Users\BLuttgenau\Documents\MATLAB\RETICOLO V10 (1)\Blazed_grating_COSMIC\RETICOLO V10\reticolo_allege_v10');
retio;  % Initialize RETICOLO

%% Grating Parameters
period = 350;  % nm (RETICOLO uses nm as default)
blaze_angle = 2.9;  % degrees
antiblaze_angle = 20;  % degrees

% Calculate geometry
tan_blaze = tand(blaze_angle);
tan_antiblaze = tand(antiblaze_angle);
groove_depth = period * (tan_blaze * tan_antiblaze) / (tan_blaze + tan_antiblaze);
w_blaze = groove_depth / tan_blaze;
w_antiblaze = groove_depth / tan_antiblaze;

fprintf('=== GRATING GEOMETRY ===\n');
fprintf('Period: %.1f nm\n', period);
fprintf('Groove depth: %.2f nm\n', groove_depth);
fprintf('Blaze width: %.2f nm\n', w_blaze);
fprintf('Anti-blaze width: %.2f nm\n', w_antiblaze);
fprintf('Blaze angle: %.1f°\n', blaze_angle);
fprintf('Anti-blaze angle: %.1f°\n\n', antiblaze_angle);

%% Incident beam parameters
theta_inc = 82;  % 8° from normal (82° grazing)
phi_inc = 0;    % Azimuthal angle
pola = 3;       % 1 for TE, 2 for TM, 3 for unpolarized

fprintf('=== INCIDENT BEAM ===\n');
fprintf('Incident angle: %.1f° from normal (%.1f° grazing)\n', theta_inc, 90-theta_inc);
fprintf('Beam comes from RIGHT hitting blaze facet\n\n');

%% Setup computation parameters
nn = [30, 30];  % Number of Fourier orders [-15:15] for both x and y
                % Increase if needed for convergence

%% Energy range
energy_eV = linspace(200, 700, 51);  % 51 points for reasonable computation time
wavelength_nm = 1239.84197 ./ energy_eV;
n_energies = length(energy_eV);

%% Initialize results storage
orders = -nn(1):nn(1);
n_orders = length(orders);
efficiency_TE = zeros(n_energies, n_orders);
efficiency_TM = zeros(n_energies, n_orders);
efficiency_unpol = zeros(n_energies, n_orders);

%% Define the staircase approximation for the blazed profile
n_layers = 50;  % Number of layers for staircase approximation (increase for better accuracy)

fprintf('=== RCWA CALCULATION ===\n');
fprintf('Using %d layers for groove profile approximation\n', n_layers);
fprintf('Using %d Fourier orders\n', 2*nn(1)+1);
fprintf('Starting calculations...\n');

%% Main calculation loop
for idx = 1:n_energies
    if mod(idx-1, 5) == 0
        fprintf('Progress: %d/%d (%.1f%%)\n', idx, n_energies, (idx-1)/n_energies*100);
    end
    
    wavelength = wavelength_nm(idx);
    
    % Get X-ray optical constants
    [n_gold, k_gold] = get_gold_constants_henke(energy_eV(idx));
    [n_si, k_si] = get_silicon_constants_henke(energy_eV(idx));
    
    % Create refractive index profiles
    % RETICOLO v10 uses n_complex = n + i*k format
    perm_gold = (n_gold + 1i*k_gold)^2;  % Convert to permittivity
    perm_si = (n_si + 1i*k_si)^2;
    perm_air = 1;  % Vacuum/air
    
    % Build the grating structure layer by layer
    % Each layer has a different gold/air pattern based on the groove profile
    
    textures = cell(n_layers + 2, 1);  % +2 for substrate and superstrate
    heights = zeros(n_layers + 1, 1);
    
    % Superstrate (air/vacuum)
    textures{1} = {1};  % Uniform air
    
    % Grating layers (staircase approximation)
    layer_thickness = groove_depth / n_layers;
    
    for layer = 1:n_layers
        % Calculate the gold width at this height
        h = (layer - 0.5) * layer_thickness;  % Height from bottom of groove
        
        % Width of gold at this height
        % At bottom (h=0): full period is gold
        % At top (h=groove_depth): following the triangular profile
        
        % For triangular/blazed profile:
        % Blaze section: x = w_blaze * (groove_depth - h) / groove_depth
        % Anti-blaze: similar calculation
        
        fraction_height = h / groove_depth;
        
        % Calculate where the gold/air boundary is at this height
        if h < groove_depth
            % Gold extends from 0 to this position
            gold_end_blaze = w_blaze * (1 - fraction_height);
            
            % For the antiblaze side (approximation for asymmetric profile)
            % This creates a sawtooth where gold fills under the profile
            gold_start_antiblaze = w_blaze + w_antiblaze * fraction_height;
            
            % Create the texture for this layer
            % Format: {background_perm, [x1, x2, perm], [x3, x4, perm], ...}
            % Positions are in units of the period
            
            if gold_end_blaze > 0
                % Simple approximation: gold from 0 to gold_end position
                textures{layer + 1} = {perm_air, ...
                    [0, gold_end_blaze/period, perm_gold]};
            else
                textures{layer + 1} = {perm_air};  % All air
            end
        else
            textures{layer + 1} = {perm_air};  % All air above groove
        end
        
        heights(layer) = layer_thickness;
    end
    
    % Substrate (silicon)
    textures{n_layers + 2} = {perm_si};  % Uniform silicon
    heights(n_layers + 1) = 0;   % Semi-infinite substrate
    
    % Alternative: More accurate triangular profile
    % For better accuracy, define the exact triangular profile
    for layer = 1:n_layers
        h_bottom = (layer - 1) * layer_thickness;
        h_top = layer * layer_thickness;
        h_center = (h_bottom + h_top) / 2;
        
        % Calculate gold coverage at this layer
        % For a true blazed grating, we need to follow the sawtooth profile
        
        % Blaze facet: line from (0,0) to (w_blaze, groove_depth)
        % If h < groove_depth:
        %   At height h, blaze extends from 0 to w_blaze*(1-h/groove_depth)
        
        % Anti-blaze facet: line from (w_blaze, groove_depth) to (period, 0)
        % At height h, extends from w_blaze + (period-w_blaze)*h/groove_depth to period
        
        if h_center <= groove_depth
            % Calculate intersection points with the triangular profile
            
            % Blaze section (left side)
            x_blaze_end = w_blaze * (groove_depth - h_center) / groove_depth;
            
            % Anti-blaze section (right side)  
            x_antiblaze_start = w_blaze + w_antiblaze * h_center / groove_depth;
            
            % Define the layer pattern
            if x_blaze_end > 0 && x_antiblaze_start < period
                % Gold on left (under blaze) and right (under antiblaze)
                textures{layer + 1} = {perm_air, ...
                    [0, x_blaze_end/period, perm_gold], ...
                    [x_antiblaze_start/period, 1, perm_gold]};
            elseif x_blaze_end > 0
                % Only blaze side has gold
                textures{layer + 1} = {perm_air, ...
                    [0, x_blaze_end/period, perm_gold]};
            elseif x_antiblaze_start < period
                % Only antiblaze side has gold
                textures{layer + 1} = {perm_air, ...
                    [x_antiblaze_start/period, 1, perm_gold]};
            else
                % No gold at this height (above groove)
                textures{layer + 1} = {perm_air};
            end
        else
            textures{layer + 1} = {perm_air};
        end
    end
    for layer = 1:n_layers
        h_center = (layer - 0.5) * layer_thickness;
        
        if h_center <= groove_depth
            % For proper blaze orientation for negative orders:
            % The profile should rise from right to left
            % This means gold at the RIGHT side for lower layers
            
            % Corrected profile for negative order blazing:
            % At height h, gold extends from:
            % - Left boundary: 0
            % - Right boundary follows the sawtooth
            
            x_profile = mod(h_center / tan_blaze, period) / period;
            
            textures{layer + 1} = {perm_air, ...
                [x_profile, 1, perm_gold]};  % Gold on the right side
        else
            textures{layer + 1} = {perm_air};
        end
    end
    
    % CORRECT RETICOLO v10 INITIALIZATION AND CALCULATION
    
    % Method 1: Using the classical RETICOLO sequence
    init = res0; % Initialize and get init structure
    
    % Define incident wave
    % For 1D grating (period only in x), use 2-element nn
    nn_use = [nn(1), 0];  % [n_x, n_y] for 1D grating
    
    % Calculate k_parallel (this is critical)
    k0 = 2*pi/wavelength;
    k_parallel = sin(theta_inc * pi/180);  % Normalized k_parallel/k0
    
    % Set up the grating problem
    % For 1D grating in RETICOLO v10:
    grating = res1(init, wavelength, period, textures, nn_use, k_parallel, pola);
    
    % Calculate
    result = res2(grating, 0, 1); % 0 for top, 1 for reflection
    
    % Alternative Method 2: Direct call (if Method 1 doesn't work)
    % Try the simplified syntax:
    % [ef_r, ef_t, m_orders] = reti_efficacite(wavelength, period, textures, ...
    %                                           nn(1), theta_inc, pola);
    
    % Extract results
    % The result structure contains diffraction efficiencies
    
    % Get diffraction orders
    if isfield(result, 'order')
        m_orders = result.order;
    elseif isfield(result, 'm')
        m_orders = result.m;
    else
        % For 1D grating, orders are typically -nn(1):nn(1)
        m_orders = -nn(1):nn(1);
    end
    
    % Get efficiencies
    if isfield(result, 'eff_r')
        % Reflection efficiencies
        eff_data = result.eff_r;
    elseif isfield(result, 'R')
        eff_data = result.R;
    else
        % Debug: see what fields are available
        if idx == 1
            fprintf('Available fields in result:\n');
            disp(fieldnames(result));
        end
        error('Cannot find efficiency field');
    end
    
    % Separate TE and TM
    if size(eff_data, 1) >= 2
        effTE_R = eff_data(1, :);
        effTM_R = eff_data(2, :);
    else
        effTE_R = eff_data;
        effTM_R = eff_data;
    end
    
    % Map to your order array
    for m_idx = 1:n_orders
        m = orders(m_idx);
        reticolo_idx = find(m_orders == m);
        if ~isempty(reticolo_idx)
            efficiency_TE(idx, m_idx) = effTE_R(reticolo_idx);
            efficiency_TM(idx, m_idx) = effTM_R(reticolo_idx);
        end
    end
    
    % Unpolarized = average of TE and TM
    efficiency_unpol(idx, :) = (efficiency_TE(idx, :) + efficiency_TM(idx, :)) / 2;
end
fprintf('Calculation complete!\n\n');

%% Identify significant orders
fprintf('=== DIFFRACTION ORDERS ANALYSIS ===\n');
significant_orders = [];
for m_idx = 1:n_orders
    m = orders(m_idx);
    max_eff = max(efficiency_unpol(:, m_idx));
    if max_eff > 0.005  % 0.5% threshold
        significant_orders = [significant_orders, m];
        mean_eff = mean(efficiency_unpol(efficiency_unpol(:, m_idx) > 0, m_idx));
        fprintf('Order m=%+d: max=%.3f, mean=%.3f\n', m, max_eff, mean_eff);
    end
end

%% Plot results
figure('Position', [100, 100, 1200, 800]);

% Main efficiency map - Unpolarized
subplot(2, 2, 1);
imagesc(orders, energy_eV, efficiency_unpol);
xlabel('Diffraction Order m');
ylabel('Energy (eV)');
title('Unpolarized Diffraction Efficiency');
colorbar;
set(gca, 'YDir', 'normal');
max_unpol = max(efficiency_unpol(:));
if max_unpol > 0
    caxis([0, max_unpol]);
end

% Specific orders (0, -1, -2) vs energy
subplot(2, 2, 2);
% Find indices for orders 0, -1, -2
idx_0 = find(orders == 0);
idx_m1 = find(orders == -1);
idx_m2 = find(orders == -2);

plot(energy_eV, efficiency_unpol(:, idx_0), 'b-', 'LineWidth', 2); hold on;
plot(energy_eV, efficiency_unpol(:, idx_m1), 'r-', 'LineWidth', 2);
plot(energy_eV, efficiency_unpol(:, idx_m2), 'g-', 'LineWidth', 2);
xlabel('Energy (eV)');
ylabel('Efficiency');
title('Key Diffraction Orders vs Energy');
legend('m = 0', 'm = -1', 'm = -2', 'Location', 'best');
grid on;

% Total efficiency vs energy
subplot(2, 2, 3);
total_eff_TE = sum(efficiency_TE, 2);
total_eff_TM = sum(efficiency_TM, 2);
total_eff_unpol = sum(efficiency_unpol, 2);

plot(energy_eV, total_eff_TE, 'b-', 'LineWidth', 2); hold on;
plot(energy_eV, total_eff_TM, 'r-', 'LineWidth', 2);
plot(energy_eV, total_eff_unpol, 'k--', 'LineWidth', 2);
xlabel('Energy (eV)');
ylabel('Total Efficiency');
title('Total Diffraction Efficiency vs Energy');
legend('TE', 'TM', 'Unpolarized', 'Location', 'best');
grid on;
ylim([0, 1.1]);

% Order distribution at middle energy
subplot(2, 2, 4);
mid_idx = round(length(energy_eV)/2);
bar(orders, efficiency_unpol(mid_idx, :), 'FaceColor', [0.2 0.6 0.8]);
xlabel('Diffraction Order m');
ylabel('Efficiency');
title(sprintf('Order Distribution at %.0f eV', energy_eV(mid_idx)));
grid on;
xlim([min(orders)-0.5, max(orders)+0.5]);
% Highlight the key orders
hold on;
if ~isempty(idx_0)
    bar(0, efficiency_unpol(mid_idx, idx_0), 'FaceColor', 'b');
end
if ~isempty(idx_m1)
    bar(-1, efficiency_unpol(mid_idx, idx_m1), 'FaceColor', 'r');
end
if ~isempty(idx_m2)
    bar(-2, efficiency_unpol(mid_idx, idx_m2), 'FaceColor', 'g');
end

% Main title
sgtitle(sprintf('RCWA Blazed Grating: period=%.0f nm, h=%.1f nm, Blaze=%.1f°, θ_{inc}=%.1f°', ...
                period, groove_depth, blaze_angle, theta_inc));

% Save results
save('rcwa_blazed_grating_results.mat', 'energy_eV', 'wavelength_nm', 'orders', ...
     'efficiency_TE', 'efficiency_TM', 'efficiency_unpol', ...
     'period', 'h', 'blaze_angle', 'theta_inc');

% Print summary
fprintf('\n=== CALCULATION COMPLETE ===\n');
fprintf('Results saved to rcwa_blazed_grating_results.mat\n');
fprintf('\nEfficiency Summary:\n');
[~, idx500] = min(abs(energy_eV - 500));
fprintf('At %.0f eV:\n', energy_eV(idx500));
fprintf('  Total: TE=%.3f, TM=%.3f, Unpol=%.3f\n', ...
        total_eff_TE(idx500), total_eff_TM(idx500), total_eff_unpol(idx500));
if ~isempty(idx_0)
    fprintf('  m=0:  %.3f\n', efficiency_unpol(idx500, idx_0));
end
if ~isempty(idx_m1)
    fprintf('  m=-1: %.3f\n', efficiency_unpol(idx500, idx_m1));
end
if ~isempty(idx_m2)
    fprintf('  m=-2: %.3f\n', efficiency_unpol(idx500, idx_m2));
end


%% Final summary and validation
fprintf('\n=== SIMULATION SUMMARY ===\n');
fprintf('Grating parameters:\n');
fprintf('  Period: %.0f nm\n', period);
fprintf('  Groove depth: %.2f nm\n', groove_depth);
fprintf('  Blaze angle: %.1f°\n', blaze_angle);
fprintf('  Anti-blaze angle: %.1f°\n', antiblaze_angle);
fprintf('\nIncident beam:\n');
fprintf('  Angle: %.1f° from normal (%.1f° grazing)\n', theta_inc, 90-theta_inc);
fprintf('  Direction: From RIGHT, hitting blaze facet\n');
fprintf('\nComputation parameters:\n');
fprintf('  Energy range: %.0f - %.0f eV\n', min(energy_eV), max(energy_eV));
fprintf('  Number of energy points: %d\n', n_energies);
fprintf('  Fourier orders: %d (-%d to +%d)\n', 2*nn(1)+1, nn(1), nn(1));
fprintf('  Staircase layers: %d\n', n_layers);

% Run validation
validate_energy_conservation(efficiency_unpol, orders);

% Optional: test convergence at middle energy
mid_idx = round(n_energies/2);
analyze_convergence(period, wavelength_nm(mid_idx), textures, theta_inc, phi_inc);

% Optional: export results
% export_results(energy_eV, efficiency_unpol, orders);

fprintf('\n=== CALCULATION COMPLETE ===\n');

