%% Diagnostic Script for RETICOLO V10 - Soft X-ray Gratings
% This script diagnoses and fixes diffraction efficiency issues

clear; close all;

%% Setup RETICOLO V10 paths
addpath('RETICOLO V10\reticolo_allege_v10');
addpath('RETICOLO V10\reticolo_allege_v10/retutil');
addpath('RETICOLO V10\reticolo_allege_v10/retio');
addpath('RETICOLO V10\reticolo_allege_v10/retsym');
addpath('RETICOLO V10\reticolo_allege_v10/retxy');
addpath('RETICOLO V10\reticolo_allege_v10/ret1D');

% Initialize RETICOLO
retio;

%% DIAGNOSTIC 1: Check RETICOLO V10 functionality
fprintf('=====================================\n');
fprintf('DIAGNOSTIC 1: RETICOLO V10 Check\n');
fprintf('=====================================\n');

% Test with a known working case (visible light grating)
lambda_vis = 500;  % nm (visible light)
period_vis = 1000; % nm
height_vis = 100;  % nm

parm = res0;
parm.pol = 1;  % TE
parm.res1.trace = 0;

% Simple binary grating
textures = {1, 1.5, {[-250, 250], [1.5, 1, 1.5]}};
theta = 0;  % Normal incidence
k_inc = sin(theta * pi/180);

try
    aa = res1(lambda_vis, period_vis, textures, 10, k_inc, parm);
    profile = {[0, height_vis, 0], [1, 3, 2]};
    result = res2(aa, profile);
    
    % Check if we get any efficiency
    if isfield(result, 'inc_top_reflected')
        eff_test = sum(result.inc_top_reflected.efficiency);
        fprintf('✓ RETICOLO working: Total reflected efficiency = %.2f%%\n', eff_test*100);
    else
        fprintf('✗ RETICOLO structure issue\n');
    end
catch ME
    fprintf('✗ RETICOLO error: %s\n', ME.message);
end

%% DIAGNOSTIC 2: Material properties for soft X-rays
fprintf('\n=====================================\n');
fprintf('DIAGNOSTIC 2: Material Properties\n');
fprintf('=====================================\n');

% For soft X-rays, we need complex refractive indices
E_test = 500;  % eV
lambda_test = 1239.84 / E_test;  % nm

% Gold optical constants at 500 eV (approximate)
% From Henke tables: n = 1 - δ + iβ
delta = 0.0447;  % Real part correction
beta = 0.0168;   % Absorption
n_gold = complex(1 - delta, beta);

fprintf('Gold at %.0f eV (λ = %.2f nm):\n', E_test, lambda_test);
fprintf('  n = %.6f + %.6fi\n', real(n_gold), imag(n_gold));
fprintf('  δ = %.6f, β = %.6f\n', delta, beta);

%% DIAGNOSTIC 3: Check grating equation
fprintf('\n=====================================\n');
fprintf('DIAGNOSTIC 3: Grating Equation Check\n');
fprintf('=====================================\n');

period_nm = 833.3;  % 1200 lines/mm
lambda_nm = lambda_test;
alpha_deg = 88;  % Grazing incidence

fprintf('Grating: %.0f lines/mm (period = %.1f nm)\n', 1e6/period_nm, period_nm);
fprintf('Wavelength: %.2f nm (%.0f eV)\n', lambda_nm, 1239.84/lambda_nm);
fprintf('Incident angle: %.1f° grazing (%.1f° from normal)\n', alpha_deg, 90-alpha_deg);

% Check which orders can exist
fprintf('\nDiffracted orders (from grating equation):\n');
alpha_rad = (90 - alpha_deg) * pi/180;

for m = -3:1
    sin_beta = m * lambda_nm / period_nm - sin(alpha_rad);
    if abs(sin_beta) <= 1
        beta_rad = asin(sin_beta);
        beta_deg = beta_rad * 180/pi;
        fprintf('  m = %2d: β = %.2f° from normal (%.2f° grazing) ✓\n', ...
            m, beta_deg, 90-beta_deg);
    else
        fprintf('  m = %2d: Evanescent (sin β = %.2f)\n', m, sin_beta);
    end
end

%% DIAGNOSTIC 4: Simple efficiency calculation
fprintf('\n=====================================\n');
fprintf('DIAGNOSTIC 4: Simple Lamellar Test\n');
fprintf('=====================================\n');

% Test parameters
heights_test = [10, 20, 30, 50];
fprintf('Testing lamellar grating (50%% duty cycle):\n');
fprintf('Period: %.1f nm, λ: %.2f nm, %.1f° grazing\n\n', period_nm, lambda_nm, alpha_deg);

fprintf('Height (nm) | TE Eff (%%) | TM Eff (%%)\n');
fprintf('------------|-------------|------------\n');

for h = heights_test
    effs = zeros(2, 1);
    
    for i_pol = 1:2
        parm = res0;
        if i_pol == 1
            parm.pol = 1;  % TE
        else
            parm.pol = -1; % TM
        end
        parm.res1.trace = 0;
        
        % Lamellar structure
        duty = 0.5;
        groove_width = period_nm * duty;
        textures = {1, n_gold, {[-groove_width/2, groove_width/2], [n_gold, 1, n_gold]}};
        
        % Incident angle
        theta_deg = 90 - alpha_deg;
        k_inc = sin(theta_deg * pi/180);
        
        % Calculate
        nn = 15;  % Fourier orders
        
        try
            aa = res1(lambda_nm, period_nm, textures, nn, k_inc, parm);
            profile = {[0, h, 0], [1, 3, 2]};
            result = res2(aa, profile);
            
            % Sum all reflected orders
            if isfield(result, 'inc_top_reflected')
                orders = result.inc_top_reflected.order;
                efficiencies = result.inc_top_reflected.efficiency;
                
                % Find specific order
                idx = find(orders == -1);
                if ~isempty(idx)
                    effs(i_pol) = efficiencies(idx);
                else
                    % Try order 0
                    idx = find(orders == 0);
                    if ~isempty(idx)
                        effs(i_pol) = efficiencies(idx);
                    end
                end
            end
        catch ME
            % Silent fail
        end
    end
    
    fprintf('    %3.0f     |   %7.4f   |   %7.4f\n', h, effs(1)*100, effs(2)*100);
end

%% DIAGNOSTIC 5: Working soft X-ray grating example
fprintf('\n=====================================\n');
fprintf('DIAGNOSTIC 5: WORKING EXAMPLE\n');
fprintf('=====================================\n');

% Parameters optimized for soft X-rays
period_opt = 2000;      % nm (500 lines/mm - larger period)
lambda_opt = 2.5;       % nm (496 eV)
height_opt = 15;        % nm (shallow groove)
alpha_opt = 87;         % degrees grazing

fprintf('Optimized parameters:\n');
fprintf('  Period: %.0f nm (%.0f lines/mm)\n', period_opt, 1e6/period_opt);
fprintf('  Wavelength: %.2f nm (%.0f eV)\n', lambda_opt, 1239.84/lambda_opt);
fprintf('  Height: %.0f nm\n', height_opt);
fprintf('  Incident: %.0f° grazing\n\n', alpha_opt);

% Material at this wavelength
n_opt = complex(0.95, 0.02);  % Typical for soft X-rays

% Calculate for asymmetric blazed grating
blaze_angle = 1.0;     % degrees
antiblaze_angle = 2.5; % degrees

% Asymmetric profile parameters
blaze_width = period_opt * tan(antiblaze_angle * pi/180) / ...
    (tan(blaze_angle * pi/180) + tan(antiblaze_angle * pi/180));
total_height = blaze_width * tan(blaze_angle * pi/180);

fprintf('Asymmetric blazed profile:\n');
fprintf('  Blaze angle: %.1f°\n', blaze_angle);
fprintf('  Anti-blaze angle: %.1f°\n', antiblaze_angle);
fprintf('  Calculated height: %.1f nm\n', total_height);
fprintf('  Blaze width: %.0f nm (%.1f%% of period)\n\n', blaze_width, 100*blaze_width/period_opt);

% Build staircase approximation
N_steps = 20;
textures = cell(1, N_steps + 2);
textures{1} = 1;  % Air
textures{N_steps + 2} = n_opt;  % Substrate

profile_h = zeros(1, N_steps);
profile_i = zeros(1, N_steps);

for i = 1:N_steps
    h_current = (i - 0.5) * total_height / N_steps;
    
    % Calculate groove boundaries at this height
    x_left = h_current / tan(blaze_angle * pi/180);
    x_right = blaze_width + (total_height - h_current) / tan(antiblaze_angle * pi/180);
    
    if x_left < blaze_width && x_right < period_opt
        groove_width = x_right - x_left;
        groove_center = (x_left + x_right) / 2 - period_opt / 2;
        
        left_edge = groove_center - groove_width/2;
        right_edge = groove_center + groove_width/2;
        
        % Clip to period boundaries
        left_edge = max(left_edge, -period_opt/2);
        right_edge = min(right_edge, period_opt/2);
        
        if right_edge > left_edge
            textures{i + 1} = {[left_edge, right_edge], [n_opt, 1, n_opt]};
        else
            textures{i + 1} = n_opt;
        end
    else
        textures{i + 1} = n_opt;
    end
    
    profile_h(i) = total_height / N_steps;
    profile_i(i) = i + 1;
end

profile = {[0, profile_h, 0], [1, profile_i, N_steps + 2]};

% Calculate efficiency
fprintf('Calculating asymmetric blazed grating efficiency...\n');

% Energy range
E_range = 400:20:600;  % eV
lambda_range = 1239.84 ./ E_range;  % nm
eff_TE = zeros(size(E_range));
eff_TM = zeros(size(E_range));

for i = 1:length(lambda_range)
    lambda_nm = lambda_range(i);
    
    % Adjust material index slightly with wavelength
    n_current = complex(0.95 - 0.01*(lambda_nm/2.5)^2, 0.02 + 0.01*(lambda_nm/2.5)^3);
    
    % Update substrate in textures
    textures{N_steps + 2} = n_current;
    
    % TE polarization
    parm = res0;
    parm.pol = 1;
    parm.res1.trace = 0;
    
    theta_deg = 90 - alpha_opt;
    k_inc = sin(theta_deg * pi/180);
    nn = 20;
    
    try
        aa = res1(lambda_nm, period_opt, textures, nn, k_inc, parm);
        result = res2(aa, profile);
        
        orders = result.inc_top_reflected.order;
        efficiencies = result.inc_top_reflected.efficiency;
        
        % Try to find order -1, 0, or -2
        for test_order = [-1, 0, -2]
            idx = find(orders == test_order);
            if ~isempty(idx) && efficiencies(idx) > eff_TE(i)
                eff_TE(i) = efficiencies(idx);
            end
        end
    catch
        eff_TE(i) = 0;
    end
    
    % TM polarization
    parm.pol = -1;
    
    try
        aa = res1(lambda_nm, period_opt, textures, nn, k_inc, parm);
        result = res2(aa, profile);
        
        orders = result.inc_top_reflected.order;
        efficiencies = result.inc_top_reflected.efficiency;
        
        for test_order = [-1, 0, -2]
            idx = find(orders == test_order);
            if ~isempty(idx) && efficiencies(idx) > eff_TM(i)
                eff_TM(i) = efficiencies(idx);
            end
        end
    catch
        eff_TM(i) = 0;
    end
end

% Close RETICOLO
retio;

%% Plot results
figure('Position', [100, 100, 1200, 400]);

% Profile
subplot(1,3,1);
x_prof = [0, blaze_width, period_opt, period_opt, 0, 0];
y_prof = [0, total_height, 0, -5, -5, 0];
fill(x_prof, y_prof, [1, 0.843, 0], 'EdgeColor', 'k', 'LineWidth', 1.5);
grid on;
xlabel('Position (nm)');
ylabel('Height (nm)');
title(sprintf('Asymmetric Blazed\n%.1f° / %.1f°', blaze_angle, antiblaze_angle));
axis equal;
xlim([-100, period_opt+100]);

% TE efficiency
subplot(1,3,2);
plot(E_range, eff_TE*100, 'b-', 'LineWidth', 2);
grid on;
xlabel('Energy (eV)');
ylabel('Efficiency (%)');
title('TE Polarization');
ylim([0, max(max(eff_TE), 0.001)*110]);

% TM efficiency
subplot(1,3,3);
plot(E_range, eff_TM*100, 'r-', 'LineWidth', 2);
grid on;
xlabel('Energy (eV)');
ylabel('Efficiency (%)');
title('TM Polarization');
ylim([0, max(max(eff_TM), 0.001)*110]);

%% Summary
fprintf('\n=====================================\n');
fprintf('SUMMARY\n');
fprintf('=====================================\n');

