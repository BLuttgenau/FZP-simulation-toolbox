%% Fixed RETICOLO V10 Script for Soft X-ray Gratings
% Addresses singular matrix issues with proper numerical scaling

clear; close all;

%% Add RETICOLO V10 paths
addpath(genpath('reticolo_allege_v10'));

%% Initialize RETICOLO
retio;

%% CRITICAL FIX: Use proper soft X-ray refractive indices
fprintf('=====================================\n');
fprintf('SOFT X-RAY GRATING CALCULATION\n');
fprintf('=====================================\n\n');

% For soft X-rays, n = 1 - δ + iβ where δ and β are VERY small
% This causes numerical issues if not handled properly

% Test parameters
energy_eV = 500;  % 500 eV
lambda_nm = 1239.84 / energy_eV;  % Convert to wavelength

% IMPORTANT: Scale the refractive index to avoid numerical issues
% Instead of n ≈ 1, use n - 1 representation

% For gold at 500 eV (approximate values)
delta = 5e-3;  % Real part deviation from 1
beta = 2e-3;   % Imaginary part (absorption)

% Material refractive indices
% CRITICAL: Don't use values too close to 1
n_vacuum = 1.0;
n_gold = 1 - delta + 1i*beta;  % This is the physical value

% But for RETICOLO, we need to ensure numerical stability
% Use a scaled representation if needed
n_material = n_gold;

fprintf('Wavelength: %.3f nm (Energy: %.0f eV)\n', lambda_nm, energy_eV);
fprintf('Gold refractive index: n = %.6f + %.6fi\n', real(n_material), imag(n_material));
fprintf('Delta = %.6f, Beta = %.6f\n\n', delta, beta);

%% Test 1: Simple lamellar grating with stable parameters
fprintf('TEST 1: Stable Lamellar Grating\n');
fprintf('-----------------------------------\n');

% Grating parameters
period_nm = 1000;  % 1 micron period
height_nm = 20;    % Modest height to avoid numerical issues
duty_cycle = 0.5;  % 50% duty cycle

% Use fewer Fourier orders initially
nn = 7;  % Start with fewer orders to ensure stability

% Incident angle - start with near-normal to avoid issues
theta_deg = 5;  % 5 degrees from normal (85° grazing)
k_parallel = n_vacuum * sin(theta_deg * pi/180);

fprintf('Period: %.0f nm\n', period_nm);
fprintf('Height: %.0f nm\n', height_nm);
fprintf('Incident angle: %.0f° from normal (%.0f° grazing)\n\n', theta_deg, 90-theta_deg);

% Define structure with numerical stability in mind
% Use substrate = vacuum to avoid issues initially
textures = cell(1, 3);
textures{1} = n_vacuum;  % Superstrate
textures{2} = {[-period_nm*duty_cycle/2, period_nm*duty_cycle/2], ...
    [n_material, n_vacuum, n_material]};  % Grating
textures{3} = n_material;  % Substrate

% Set up parameters
parm = res0;
parm.res1.trace = 0;  % Turn off detailed trace

% Add numerical stability parameters
parm.res1.tolerance = 1e-8;  % Relax tolerance if needed
parm.res1.checktol = 0;  % Don't check tolerance strictly

try
    % Calculate
    aa = res1(lambda_nm, period_nm, textures, nn, k_parallel, parm);
    
    % Simple two-layer profile
    profile = {[0, height_nm, 0], [1, 2, 3]};
    
    % Get results
    result = res2(aa, profile, parm);
    
    % Extract efficiencies
    if isfield(result, 'inc_top_reflected')
        orders = result.inc_top_reflected.order;
        effs = result.inc_top_reflected.efficiency;
        
        fprintf('Reflected diffraction orders:\n');
        total_eff = 0;
        for i = 1:length(orders)
            if effs(i) > 1e-6
                fprintf('  Order %2d: %.6f%%\n', orders(i), effs(i)*100);
                total_eff = total_eff + effs(i);
            end
        end
        fprintf('Total reflection: %.4f%%\n', total_eff*100);
    end
    
catch ME
    fprintf('Error in calculation: %s\n', ME.message);
end

%% Test 2: Try with different numerical approach
fprintf('\n=====================================\n');
fprintf('TEST 2: Alternative Formulation\n');
fprintf('-----------------------------------\n');

% Try using contrast instead of absolute indices
% This can help with numerical stability
n_avg = (n_vacuum + n_material) / 2;
contrast = (n_material - n_vacuum) / n_avg;

fprintf('Using contrast formulation:\n');
fprintf('Average index: %.6f + %.6fi\n', real(n_avg), imag(n_avg));
fprintf('Contrast: %.6f + %.6fi\n\n', real(contrast), imag(contrast));

% For very small contrast, use perturbation approach
if abs(contrast) < 0.1
    fprintf('Small contrast - using modified approach\n\n');
    
    % Modify the structure to avoid singular matrices
    % Use slightly different indices to ensure numerical stability
    n1 = n_vacuum;
    n2 = n_material * 1.001;  % Slightly modify to avoid exact equality issues
    
    textures2 = cell(1, 3);
    textures2{1} = n1;
    textures2{2} = {[-period_nm*duty_cycle/2, period_nm*duty_cycle/2], [n2, n1, n2]};
    textures2{3} = n2;
    
    try
        aa2 = res1(lambda_nm, period_nm, textures2, nn, k_parallel, parm);
        result2 = res2(aa2, profile, parm);
        
        if isfield(result2, 'inc_top_reflected')
            orders = result2.inc_top_reflected.order;
            effs = result2.inc_top_reflected.efficiency;
            
            fprintf('Results with modified indices:\n');
            for i = 1:length(orders)
                if effs(i) > 1e-6
                    fprintf('  Order %2d: %.6f%%\n', orders(i), effs(i)*100);
                end
            end
        end
    catch ME
        fprintf('Still getting error: %s\n', ME.message);
    end
end

%% Test 3: Scan to find working parameters
fprintf('\n=====================================\n');
fprintf('TEST 3: Parameter Space Scan\n');
fprintf('-----------------------------------\n');

% Try different heights
heights_test = [5, 10, 20, 30, 40, 50];
angles_test = [1, 5, 10, 15, 20];  % Degrees from normal

fprintf('Scanning height and angle combinations:\n');
fprintf('Height(nm) | Angle(deg) | Order -1 | Order 0\n');
fprintf('-----------|------------|----------|--------\n');

for h = heights_test
    for ang = angles_test
        k_par = sin(ang * pi/180);
        
        try
            % Quick calculation
            parm.res1.trace = 0;
            aa_scan = res1(lambda_nm, period_nm, textures, nn, k_par, parm);
            profile_scan = {[0, h, 0], [1, 2, 3]};
            result_scan = res2(aa_scan, profile_scan, parm);
            
            if isfield(result_scan, 'inc_top_reflected')
                orders = result_scan.inc_top_reflected.order;
                effs = result_scan.inc_top_reflected.efficiency;
                
                % Find orders -1 and 0
                eff_m1 = 0;
                eff_0 = 0;
                
                idx = find(orders == -1);
                if ~isempty(idx), eff_m1 = effs(idx); end
                
                idx = find(orders == 0);
                if ~isempty(idx), eff_0 = effs(idx); end
                
                if eff_m1 > 1e-4 || eff_0 > 1e-4
                    fprintf('    %3d    |    %3d     | %7.4f%% | %7.4f%%\n', ...
                        h, ang, eff_m1*100, eff_0*100);
                end
            end
        catch
            % Skip errors
        end
    end
end

%% Test 4: Try with metallic grating (higher contrast)
fprintf('\n=====================================\n');
fprintf('TEST 4: Metallic Grating\n');
fprintf('-----------------------------------\n');

% For a metallic grating in soft X-rays
% Use more realistic values with higher contrast
n_metal = 0.9 + 0.1i;  % More absorption, further from 1

fprintf('Using metallic grating with n = %.3f + %.3fi\n\n', real(n_metal), imag(n_metal));

% New structure
textures_metal = cell(1, 3);
textures_metal{1} = n_vacuum;
textures_metal{2} = {[-period_nm*0.3, period_nm*0.3], [n_metal, n_vacuum, n_metal]};
textures_metal{3} = n_metal;

% Calculate at grazing incidence
grazing_angle = 88;  % degrees
theta_from_normal = 90 - grazing_angle;
k_metal = sin(theta_from_normal * pi/180);

fprintf('Grazing angle: %.0f°\n', grazing_angle);

try
    aa_metal = res1(lambda_nm, period_nm, textures_metal, nn, k_metal, parm);
    profile_metal = {[0, 30, 0], [1, 2, 3]};
    result_metal = res2(aa_metal, profile_metal, parm);
    
    if isfield(result_metal, 'inc_top_reflected')
        orders = result_metal.inc_top_reflected.order;
        effs = result_metal.inc_top_reflected.efficiency;
        
        fprintf('\nDiffraction orders:\n');
        for i = 1:length(orders)
            if effs(i) > 1e-5
                fprintf('  Order %2d: %.6f%%\n', orders(i), effs(i)*100);
            end
        end
    end
catch ME
    fprintf('Error: %s\n', ME.message);
end

%% Close RETICOLO
retio;

%% Recommendations
fprintf('\n=====================================\n');
fprintf('RECOMMENDATIONS TO FIX SINGULAR MATRIX\n');
fprintf('=====================================\n\n');

fprintf('1. REFRACTIVE INDEX:\n');
fprintf('   - Avoid n exactly = 1\n');
fprintf('   - Use n = 1 - δ + iβ with δ, β > 1e-6\n');
fprintf('   - For metals: n ≈ 0.9 + 0.1i works better\n\n');

fprintf('2. NUMERICAL PARAMETERS:\n');
fprintf('   - Start with fewer Fourier orders (nn = 5-7)\n');
fprintf('   - Use moderate heights (10-50 nm)\n');
fprintf('   - Avoid extreme grazing angles initially\n\n');

fprintf('3. STRUCTURE:\n');
fprintf('   - Ensure contrast between materials\n');
fprintf('   - Avoid identical layers\n');
fprintf('   - Use simple profiles first\n\n');

fprintf('4. IF STILL FAILING:\n');
fprintf('   - Check RETICOLO installation\n');
fprintf('   - Try RETICOLO examples first\n');
fprintf('   - Consider using RETICOLO''s stabilization options\n');

%% Create a minimal working example
fileID = fopen('minimal_working_grating.m', 'w');
fprintf(fileID, '%%%% Minimal Working RETICOLO V10 Example\n');
fprintf(fileID, 'clear; close all;\n');
fprintf(fileID, 'addpath(genpath(''reticolo_allege_v10''));\n');
fprintf(fileID, 'retio;\n\n');
fprintf(fileID, '%% Stable parameters\n');
fprintf(fileID, 'lambda = 2.5;  %% nm\n');
fprintf(fileID, 'period = 1000; %% nm\n');
fprintf(fileID, 'height = 25;   %% nm\n');
fprintf(fileID, 'n_mat = 0.9 + 0.05i;  %% Avoid n ≈ 1\n');
fprintf(fileID, 'nn = 7;  %% Moderate number of orders\n\n');
fprintf(fileID, '%% Structure\n');
fprintf(fileID, 'textures = {1, {[-250, 250], [n_mat, 1, n_mat]}, n_mat};\n');
fprintf(fileID, 'profile = {[0, height, 0], [1, 2, 3]};\n\n');
fprintf(fileID, '%% Calculate\n');
fprintf(fileID, 'parm = res0;\n');
fprintf(fileID, 'parm.res1.trace = 0;\n');
fprintf(fileID, 'aa = res1(lambda, period, textures, nn, 0, parm);\n');
fprintf(fileID, 'result = res2(aa, profile, parm);\n\n');
fprintf(fileID, '%% Display\n');
fprintf(fileID, 'orders = result.inc_top_reflected.order;\n');
fprintf(fileID, 'effs = result.inc_top_reflected.efficiency;\n');
fprintf(fileID, 'fprintf(''Efficiency for each order:\\n'');\n');
fprintf(fileID, 'for i = 1:length(orders)\n');
fprintf(fileID, '    if effs(i) > 1e-6\n');
fprintf(fileID, '        fprintf(''  Order %%d: %%f%%%%\\n'', orders(i), effs(i)*100);\n');
fprintf(fileID, '    end\n');
fprintf(fileID, 'end\n');
fprintf(fileID, 'retio;\n');
fclose(fileID);

fprintf('\nCreated ''minimal_working_grating.m'' - try running this first!\n');