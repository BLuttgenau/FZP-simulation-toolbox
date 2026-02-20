%% Working RETICOLO V10 Script with Multiple Diffraction Orders
% Properly configured for soft X-ray gratings with multiple orders

clear; close all;
addpath(genpath('reticolo_allege_v10'));
retio;

%% Understanding Diffraction Orders
fprintf('=====================================\n');
fprintf('MULTI-ORDER DIFFRACTION GRATING SETUP\n');
fprintf('=====================================\n\n');

% For diffraction orders to exist, they must satisfy:
% sin(θ_m) = sin(θ_i) + m*λ/d
% For the order to propagate: |sin(θ_m)| ≤ 1

% Key: λ/d ratio determines how many orders can exist
% For soft X-rays (λ ~ 1-5 nm) and typical gratings (d ~ 100-1000 nm)
% We need appropriate combinations

%% Test 1: Find parameters that give multiple orders
fprintf('Finding optimal λ/d ratio for multiple orders...\n\n');

% Test parameters
lambda_nm = 2.5;  % Soft X-ray wavelength
test_periods = [10, 20, 50, 100, 200, 500, 1000];  % nm

fprintf('λ = %.1f nm\n', lambda_nm);
fprintf('Period (nm) | λ/d    | Max order | Orders present\n');
fprintf('------------|--------|-----------|---------------\n');

n_mat = 0.9 + 0.05i;  % Metallic material
nn = 21;  % Request many orders to see what exists

for period = test_periods
    ratio = lambda_nm / period;
    
    % Calculate maximum possible order at normal incidence
    max_order_theoretical = floor(period / lambda_nm);
    
    % Quick calculation
    textures = {1, {[-period*0.25, period*0.25], [n_mat, 1, n_mat]}, n_mat};
    profile = {[0, 20, 0], [1, 2, 3]};
    
    parm = res0;
    parm.res1.trace = 0;
    
    try
        aa = res1(lambda_nm, period, textures, nn, 0, parm);
        result = res2(aa, profile, parm);
        
        orders = result.inc_top_reflected.order;
        effs = result.inc_top_reflected.efficiency;
        
        % Count propagating orders (with any efficiency)
        propagating_orders = [];
        for i = 1:length(orders)
            % Check if this order exists (even with tiny efficiency)
            if abs(orders(i)) <= max_order_theoretical
                propagating_orders = [propagating_orders, orders(i)];
            end
        end
        
        fprintf('   %4.0f    | %.4f |    %2d     | %d to %d\n', ...
            period, ratio, max_order_theoretical, ...
            min(propagating_orders), max(propagating_orders));
    catch
        fprintf('   %4.0f    | %.4f |    --     | Error\n', period, ratio);
    end
end

%% Test 2: Optimal grating for multiple orders
fprintf('\n=====================================\n');
fprintf('OPTIMIZED MULTI-ORDER GRATING\n');
fprintf('=====================================\n\n');

% Choose parameters that will give multiple orders
lambda_nm = 2.5;      % Soft X-ray
period_nm = 50;       % Small period to get multiple orders
height_nm = 10;       % Modest height
duty_cycle = 0.4;     % 40% duty cycle

% This gives λ/d = 0.05, allowing orders -20 to +20 theoretically

fprintf('Optimized parameters:\n');
fprintf('  Wavelength: %.1f nm\n', lambda_nm);
fprintf('  Period: %.0f nm\n', period_nm);
fprintf('  λ/d ratio: %.3f\n', lambda_nm/period_nm);
fprintf('  Height: %.0f nm\n', height_nm);
fprintf('  Duty cycle: %.0f%%\n\n', duty_cycle*100);

% Material
n_metal = 0.85 + 0.08i;  % Typical metal for soft X-rays

% Structure
textures = {1, ...
    {[-period_nm*duty_cycle/2, period_nm*duty_cycle/2], [n_metal, 1, n_metal]}, ...
    n_metal};

% More Fourier orders for accuracy
nn = 41;  % Use many orders

% Calculate at different incident angles
incident_angles = [0, 30, 60, 85];  % Degrees from normal

figure('Position', [100, 100, 1400, 800]);

for idx = 1:length(incident_angles)
    theta = incident_angles(idx);
    k_parallel = sin(theta * pi/180);
    
    fprintf('Incident angle: %.0f° from normal (%.0f° grazing)\n', theta, 90-theta);
    
    % Calculate
    parm = res0;
    parm.res1.trace = 0;
    
    aa = res1(lambda_nm, period_nm, textures, nn, k_parallel, parm);
    result = res2(aa, {[0, height_nm, 0], [1, 2, 3]}, parm);
    
    % Extract results
    orders = result.inc_top_reflected.order;
    effs = result.inc_top_reflected.efficiency;
    
    % Display significant orders
    fprintf('  Diffraction orders with >0.01%% efficiency:\n');
    significant_orders = [];
    significant_effs = [];
    
    for i = 1:length(orders)
        if effs(i) > 1e-4  % 0.01% threshold
            fprintf('    Order %3d: %.3f%%\n', orders(i), effs(i)*100);
            significant_orders = [significant_orders, orders(i)];
            significant_effs = [significant_effs, effs(i)];
        end
    end
    
    if isempty(significant_orders)
        fprintf('    No significant diffraction\n');
    end
    fprintf('\n');
    
    % Plot
    subplot(2, 2, idx);
    bar(orders, effs*100, 'FaceColor', [0.2, 0.5, 0.8]);
    xlabel('Diffraction Order');
    ylabel('Efficiency (%)');
    title(sprintf('θ_{inc} = %.0f° (%.0f° grazing)', theta, 90-theta));
    grid on;
    xlim([min(orders)-1, max(orders)+1]);
    
    % Mark propagating vs evanescent orders
    lambda_d = lambda_nm / period_nm;
    max_prop_order = floor(1/lambda_d);
    hold on;
    plot([-max_prop_order, -max_prop_order], ylim, 'r--', 'LineWidth', 1);
    plot([max_prop_order, max_prop_order], ylim, 'r--', 'LineWidth', 1);
    hold off;
end

%% Test 3: Blazed grating for enhanced specific order
fprintf('=====================================\n');
fprintf('BLAZED GRATING FOR ORDER ENHANCEMENT\n');
fprintf('=====================================\n\n');

% Create blazed profile to enhance order -1
N_steps = 10;  % Staircase approximation

textures_blazed = cell(1, N_steps + 2);
textures_blazed{1} = 1;  % Vacuum
textures_blazed{N_steps + 2} = n_metal;  % Substrate

for i = 1:N_steps
    % Linear blaze profile
    groove_frac = 1 - (i-0.5)/N_steps;
    groove_width = period_nm * groove_frac * duty_cycle;
    
    textures_blazed{i+1} = {[-groove_width/2, groove_width/2], [n_metal, 1, n_metal]};
end

% Heights
step_height = height_nm / N_steps;
heights = repmat(step_height, 1, N_steps);
profile_blazed = {[0, heights, 0], [1, 2:(N_steps+1), N_steps+2]};

% Calculate at optimal angle
theta_opt = 30;  % degrees
k_opt = sin(theta_opt * pi/180);

fprintf('Blazed grating with %d steps\n', N_steps);
fprintf('Incident angle: %.0f°\n\n', theta_opt);

aa_blazed = res1(lambda_nm, period_nm, textures_blazed, nn, k_opt, parm);
result_blazed = res2(aa_blazed, profile_blazed, parm);

orders_b = result_blazed.inc_top_reflected.order;
effs_b = result_blazed.inc_top_reflected.efficiency;

fprintf('Enhanced diffraction orders:\n');
for i = 1:length(orders_b)
    if effs_b(i) > 1e-3  % 0.1% threshold
        fprintf('  Order %3d: %.3f%%', orders_b(i), effs_b(i)*100);
        if orders_b(i) == -1
            fprintf(' ← Target order');
        end
        fprintf('\n');
    end
end

%% Test 4: Scan wavelengths for a fixed grating
fprintf('\n=====================================\n');
fprintf('WAVELENGTH SCAN FOR FIXED GRATING\n');
fprintf('=====================================\n\n');

% Fixed grating
period_fixed = 100;  % nm
fprintf('Fixed grating period: %.0f nm\n\n', period_fixed);

% Wavelength range
wavelengths = [1, 2, 3, 5, 10, 20];  % nm

fprintf('λ (nm) | λ/d    | Orders present | Primary order\n');
fprintf('-------|--------|----------------|---------------\n');

for lam = wavelengths
    ratio = lam / period_fixed;
    
    % Simple calculation
    textures_simple = {1, {[-period_fixed*0.3, period_fixed*0.3], [n_metal, 1, n_metal]}, n_metal};
    
    try
        aa_scan = res1(lam, period_fixed, textures_simple, 31, 0, parm);
        result_scan = res2(aa_scan, {[0, 15, 0], [1, 2, 3]}, parm);
        
        orders_scan = result_scan.inc_top_reflected.order;
        effs_scan = result_scan.inc_top_reflected.efficiency;
        
        % Find orders with significant efficiency
        sig_orders = orders_scan(effs_scan > 1e-4);
        
        % Find primary order
        [max_eff, max_idx] = max(effs_scan);
        primary_order = orders_scan(max_idx);
        
        if ~isempty(sig_orders)
            fprintf(' %4.1f  | %.4f | %2d to %2d      |      %2d (%.1f%%)\n', ...
                lam, ratio, min(sig_orders), max(sig_orders), ...
                primary_order, max_eff*100);
        else
            fprintf(' %4.1f  | %.4f |     None       |      --\n', lam, ratio);
        end
    catch
        fprintf(' %4.1f  | %.4f |     Error      |      --\n', lam, ratio);
    end
end

retio;

%% Create corrected minimal example
fprintf('\n=====================================\n');
fprintf('Creating corrected minimal example...\n');

fid = fopen('multi_order_grating.m', 'w');
fprintf(fid, '%%%% RETICOLO V10 - Multi-Order Grating Example\n');
fprintf(fid, '%% This example produces multiple diffraction orders\n\n');
fprintf(fid, 'clear; close all;\n');
fprintf(fid, 'addpath(genpath(''reticolo_allege_v10''));\n');
fprintf(fid, 'retio;\n\n');
fprintf(fid, '%% Parameters chosen for multiple orders\n');
fprintf(fid, 'lambda = 2.5;     %% nm - soft X-ray\n');
fprintf(fid, 'period = 50;      %% nm - small period for multiple orders\n');
fprintf(fid, 'height = 10;      %% nm\n');
fprintf(fid, 'n_mat = 0.85 + 0.08i;  %% Metal\n');
fprintf(fid, 'duty = 0.4;       %% 40%% duty cycle\n\n');
fprintf(fid, '%% Key: λ/d = %.3f allows orders %d to %d\n', 2.5/50, -floor(50/2.5), floor(50/2.5));
fprintf(fid, '\n%% Structure\n');
fprintf(fid, 'nn = 41;  %% Many Fourier orders needed\n');
fprintf(fid, 'groove_width = period * duty;\n');
fprintf(fid, 'textures = {1, {[-groove_width/2, groove_width/2], [n_mat, 1, n_mat]}, n_mat};\n');
fprintf(fid, 'profile = {[0, height, 0], [1, 2, 3]};\n\n');
fprintf(fid, '%% Calculate\n');
fprintf(fid, 'parm = res0;\n');
fprintf(fid, 'parm.res1.trace = 0;\n');
fprintf(fid, 'theta_inc = 30;  %% degrees from normal\n');
fprintf(fid, 'k_parallel = sin(theta_inc * pi/180);\n\n');
fprintf(fid, 'aa = res1(lambda, period, textures, nn, k_parallel, parm);\n');
fprintf(fid, 'result = res2(aa, profile, parm);\n\n');
fprintf(fid, '%% Display all orders\n');
fprintf(fid, 'orders = result.inc_top_reflected.order;\n');
fprintf(fid, 'effs = result.inc_top_reflected.efficiency;\n\n');
fprintf(fid, 'fprintf(''Diffraction orders:\\n'');\n');
fprintf(fid, 'fprintf(''Order | Efficiency\\n'');\n');
fprintf(fid, 'fprintf(''------|----------\\n'');\n');
fprintf(fid, 'for i = 1:length(orders)\n');
fprintf(fid, '    if effs(i) > 1e-6\n');
fprintf(fid, '        fprintf('' %%3d  |  %%.4f%%%%\\n'', orders(i), effs(i)*100);\n');
fprintf(fid, '    end\n');
fprintf(fid, 'end\n\n');
fprintf(fid, '%% Plot\n');
fprintf(fid, 'bar(orders, effs*100);\n');
fprintf(fid, 'xlabel(''Diffraction Order'');\n');
fprintf(fid, 'ylabel(''Efficiency (%%)'')\n');
fprintf(fid, 'title(sprintf(''λ/d = %%.3f, θ = %%.0f°'', lambda/period, theta_inc));\n');
fprintf(fid, 'grid on;\n\n');
fprintf(fid, 'retio;\n');
fclose(fid);

fprintf('\nCreated ''minimal_working_grating.m'' - try running this first!\n');
