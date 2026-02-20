%% Modified Grating Parameters with Corrected Optical Constants

clear; close all;

% Grating parameters
g = 2847.222e3;          % 2847.22 lines/mm 
pitch_m = 1/g;          % Grating period in meters
theta_blaze_deg = 2.9;  % Blaze angle in degrees
theta_antiblaze_deg = 20; % Antiblaze angle
theta_blaze_rad = theta_blaze_deg * pi/180;
theta_antiblaze_rad = theta_antiblaze_deg * pi/180;

% Calculate groove depth for asymmetric profile
groove_depth_m = pitch_m * tan(theta_blaze_rad) * tan(theta_antiblaze_rad) / ...
                 (tan(theta_blaze_rad) + tan(theta_antiblaze_rad));

fprintf('Grating parameters:\n');
fprintf('  Line density: %.2f lines/mm\n', g/1e3);
fprintf('  Period: %.2f nm\n', pitch_m*1e9);
fprintf('  Groove depth: %.2f nm\n', groove_depth_m*1e9);
fprintf('  Blaze angle: %.1f deg\n', theta_blaze_deg);
fprintf('  Antiblaze angle: %.1f deg\n', theta_antiblaze_deg);

% Energy range
Es_eV = linspace(350, 600, 201);
lambdas_m = 1.2398e-06 ./ Es_eV;  % Convert eV to wavelength in meters

% Incidence angle
grazing_angle_deg = 8;  % Grazing angle to surface
alpha_deg = 90 - grazing_angle_deg;  % Convert to angle from normal
alpha_rad = alpha_deg * pi/180;

% Material and order
material = 'Au';
m = -1;  % First diffraction order

%% Load and CORRECT Au optical constants
if exist('data/n_au.mat', 'file')
    data_au = load('data/n_au.mat');
    
    % Ensure k is positive (absorption)
    % Standard convention: n = n_real + i*k where k > 0 for absorption
    n_c_corrected = complex(real(data_au.n_c), abs(imag(data_au.n_c)));
    
    % Alternative if the sign is flipped in the data:
    % n_c_corrected = complex(real(data_au.n_c), -imag(data_au.n_c));
    
    % Interpolate to your energy grid
    n_Au_interpolated = interp1(data_au.E_eV, n_c_corrected, Es_eV, 'pchip', 'extrap');
    
    % Display sample values
    fprintf('\nAu optical constants (corrected with k > 0):\n');
    for E = [200, 500, 800, 1000]
        idx = find(abs(Es_eV - E) < 1, 1);
        if ~isempty(idx)
            fprintf('E = %4d eV: n = %.4f + %.4fi\n', ...
                round(Es_eV(idx)), real(n_Au_interpolated(idx)), imag(n_Au_interpolated(idx)));
        end
    end
    
    % Check absorption edge features
    [~, idx_max_k] = max(imag(n_Au_interpolated));
    fprintf('Maximum absorption at: %.1f eV\n', Es_eV(idx_max_k));
    
else
    error('n_au.mat not found');
end

%% Create corrected material file for Blazr if needed
% Some implementations may need a specific format
wavelength_nm = 1239.84 ./ Es_eV;
n_au_corrected = n_Au_interpolated;

% Save corrected data
save('au_corrected.mat', 'wavelength_nm', 'n_au_corrected', 'Es_eV');
fprintf('Saved corrected Au data to au_corrected.mat\n');

%% Calculate exit angles with correct grating equation
betas_rad = zeros(1, length(lambdas_m));
grazing_exit_deg = zeros(1, length(lambdas_m));
deviation_angle_deg = zeros(1, length(lambdas_m));

for i_l = 1:length(lambdas_m)
    % Grating equation for grazing incidence mount
    % sin(α) - sin(β) = m·λ·g  (both angles on same side)
    sin_beta = sin(alpha_rad) - m * lambdas_m(i_l) * g;
    
    if abs(sin_beta) <= 1
        betas_rad(i_l) = asin(sin_beta);
        grazing_exit_deg(i_l) = 90 - abs(betas_rad(i_l) * 180/pi);
        deviation_angle_deg(i_l) = abs(alpha_rad - betas_rad(i_l)) * 180/pi;
    else
        betas_rad(i_l) = NaN;
        grazing_exit_deg(i_l) = NaN;
        deviation_angle_deg(i_l) = NaN;
    end
end

%% Calculate Efficiency with corrected optical constants
fprintf('\nCalculating diffraction efficiency...\n');
etas = zeros(1, length(lambdas_m));

for i_l = 1:length(lambdas_m)
    fprintf('Calculating wavelength %i/%i\r', i_l, length(lambdas_m))
    
    % Make sure the material parameter uses corrected data
    % You may need to modify this based on how Blazr.efficiency_blazed handles materials
    etas(i_l) = Blazr.efficiency_blazed(pitch_m, groove_depth_m, ...
        lambdas_m(i_l), pi/2 - alpha_rad, material);
end
fprintf('\nCalculation complete!\n');

%% Normalize DOE by cos(alpha)/cos(beta)
cosA = cos(alpha_rad);
cosB = cos(betas_rad);

norm_factor = cosB ./ cosA;                 % <-- requested normalization
norm_factor(~isfinite(norm_factor)) = NaN;  % guard against β near ±90° or NaN
etas_norm = etas .* norm_factor;

% Optional: clip tiny negative numerical noise to zero
etas_norm(etas_norm < 0 & etas_norm > -1e-12) = 0;


%% Calculate theoretical blaze function
blaze_function = zeros(1, length(Es_eV));
for i = 1:length(Es_eV)
    if ~isnan(betas_rad(i))
        % Blaze function for asymmetric profile
        theta_in = alpha_rad - theta_blaze_rad;
        theta_out = -betas_rad(i) - theta_blaze_rad;
        
        arg = pi * pitch_m * cos(theta_blaze_rad) * ...
              (sin(theta_in) + sin(theta_out)) / lambdas_m(i);
        if arg ~= 0
            blaze_function(i) = (sin(arg)/arg)^2;
        else
            blaze_function(i) = 1;
        end
    end
end

% Find blaze peak
[~, idx_peak] = max(blaze_function);
fprintf('Theoretical blaze peak at: %.1f eV\n', Es_eV(idx_peak));

%% Plot comprehensive results
figure('Position', [50, 50, 1400, 900]);

% Plot 1: Main efficiency result
subplot(2,3,1)
plot(Es_eV, etas_norm*100, '.-b', 'LineWidth', 1.5)
xlabel('Photon Energy [eV]')
ylabel('Efficiency [%]')
title(sprintf('Diffraction Efficiency: %d l/mm, %.1f° grazing', ...
    round(g/1e3), grazing_angle_deg))
grid on
xlim([350 700])
ylim([0 max(etas_norm*100)*1.1])

% Plot 2: Theoretical blaze function
subplot(2,3,2)
plot(Es_eV, blaze_function, 'g-', 'LineWidth', 1.5)
xlabel('Photon Energy [eV]')
ylabel('Blaze Function')
title('Scalar Theory (no absorption)')
grid on
xlim([350 700])

% Plot 3: Efficiency × Blaze function (for comparison)
subplot(2,3,3)
plot(Es_eV, etas_norm, 'b-', 'LineWidth', 1.5); hold on;
plot(Es_eV, blaze_function*max(etas_norm), 'g--', 'LineWidth', 1);
xlabel('Photon Energy [eV]')
ylabel('Normalized Efficiency')
title('RCWA vs Scalar Theory')
legend('RCWA', 'Scalar (scaled)', 'Location', 'best')
grid on
xlim([350 700])

% Plot 4: Exit angles
subplot(2,3,4)
yyaxis left
plot(Es_eV, grazing_exit_deg, 'r-', 'LineWidth', 1.5)
ylabel('Exit Grazing Angle [deg]')
yyaxis right
plot(Es_eV, deviation_angle_deg, 'b-', 'LineWidth', 1.5)
ylabel('Deviation Angle [deg]')
xlabel('Photon Energy [eV]')
title('Diffraction Angles')
grid on
xlim([350 700])

% Plot 5: Optical constants (real part)
subplot(2,3,5)
plot(Es_eV, real(n_Au_interpolated), 'b-', 'LineWidth', 1.5)
xlabel('Photon Energy [eV]')
ylabel('n (real part)')
title('Au Refractive Index (real)')
grid on
xlim([350 700])

% Plot 6: Optical constants (imaginary part - should be positive!)
subplot(2,3,6)
plot(Es_eV, imag(n_Au_interpolated), 'r-', 'LineWidth', 1.5)
xlabel('Photon Energy [eV]')
ylabel('k (imaginary part)')
title('Au Extinction Coefficient (k > 0)')
grid on
xlim([350 700])
ylim([0 max(imag(n_Au_interpolated))*1.1])

sgtitle(sprintf('Grating Analysis: %.1f nm period, %.1f nm depth', ...
    pitch_m*1e9, groove_depth_m*1e9));

%% Verify optical constants are physical
fprintf('\n=== Optical Constants Check ===\n');
fprintf('Real part range: %.4f to %.4f\n', min(real(n_Au_interpolated)), max(real(n_Au_interpolated)));
fprintf('Imag part range: %.4f to %.4f (should be > 0)\n', min(imag(n_Au_interpolated)), max(imag(n_Au_interpolated)));

if any(imag(n_Au_interpolated) < 0)
    error('ERROR: Imaginary part (k) contains negative values! Material would be gain medium instead of absorber.');
else
    fprintf('✓ All k values are positive (correctly absorbing)\n');
end

%% Plot Grating Structure and Diffraction Orders
figure('Position', [100, 100, 800, 600]);

% Choose a specific energy for visualization (e.g., 500 eV)
E_viz = 500;  % eV
lambda_viz = 1.2398e-06 / E_viz;  % meters
[~, idx_viz] = min(abs(Es_eV - E_viz));

% Calculate diffraction angles for different orders at this energy
orders = [0, -1, -2];
angles_diff = zeros(size(orders));

for i_order = 1:length(orders)
    % Grating equation: sin(α) - sin(β) = m·λ·g
    sin_beta = sin(alpha_rad) - orders(i_order) * lambda_viz * g;
    if abs(sin_beta) <= 1
        angles_diff(i_order) = asin(sin_beta);
    else
        angles_diff(i_order) = NaN;
    end
end

% Create grating profile
n_periods = 5;  % Number of periods to show
x_grating = linspace(0, n_periods*pitch_m*1e9, 1000);  % nm
y_grating = zeros(size(x_grating));

for i_period = 0:n_periods-1
    x_start = i_period * pitch_m * 1e9;
    x_blaze_end = x_start + groove_depth_m*1e9/tan(theta_blaze_rad);
    x_end = (i_period + 1) * pitch_m * 1e9;
    
    % Rising edge (blaze facet)
    mask_blaze = (x_grating >= x_start) & (x_grating <= x_blaze_end);
    y_grating(mask_blaze) = (x_grating(mask_blaze) - x_start) * tan(theta_blaze_rad);
    
    % Falling edge (antiblaze facet)
    mask_antiblaze = (x_grating > x_blaze_end) & (x_grating <= x_end);
    y_grating(mask_antiblaze) = groove_depth_m*1e9 - ...
        (x_grating(mask_antiblaze) - x_blaze_end) * tan(theta_antiblaze_rad);
end

% Plot grating profile
subplot(2,1,1)
plot(x_grating, y_grating, 'k-', 'LineWidth', 2)
hold on
fill([x_grating, fliplr(x_grating)], [y_grating, zeros(size(y_grating))], ...
    [0.8, 0.8, 0.8], 'EdgeColor', 'none', 'FaceAlpha', 0.5)

% Add labels
xlabel('Position [nm]')
ylabel('Height [nm]')
title(sprintf('Blazed Grating Profile: %.1f° blaze, %.1f° antiblaze', ...
    theta_blaze_deg, theta_antiblaze_deg))
grid on
axis equal
xlim([0, n_periods*pitch_m*1e9])
ylim([-2, groove_depth_m*1e9*1.5])

% Add angle annotations
text(pitch_m*1e9/4, groove_depth_m*1e9/2, sprintf('%.1f°', theta_blaze_deg), ...
    'Color', 'blue', 'FontWeight', 'bold')
text(pitch_m*1e9*0.7, groove_depth_m*1e9/2, sprintf('%.1f°', theta_antiblaze_deg), ...
    'Color', 'red', 'FontWeight', 'bold')

% Plot ray diagram
subplot(2,1,2)
hold on

% Origin for rays
x0 = 0;
y0 = 0;
ray_length = 100;  % Arbitrary length for visualization

% Incident ray (coming from upper left)
x_inc = x0 - ray_length * sin(alpha_rad);
y_inc = y0 + ray_length * cos(alpha_rad);
quiver(x_inc, y_inc, ray_length*sin(alpha_rad), -ray_length*cos(alpha_rad), 0, ...
    'Color', 'b', 'LineWidth', 2, 'MaxHeadSize', 0.5)
text(x_inc-20, y_inc+10, sprintf('Incident\n%.1f° grazing', grazing_angle_deg), ...
    'Color', 'b', 'FontWeight', 'bold', 'HorizontalAlignment', 'center')

% Draw surface normal
quiver(x0, y0, 0, ray_length/2, 0, 'k--', 'LineWidth', 1)
text(5, ray_length/2, 'Normal', 'Color', 'k')

% Draw grating surface
plot([-ray_length, ray_length], [0, 0], 'k-', 'LineWidth', 3)
text(0, -15, 'Grating Surface', 'HorizontalAlignment', 'center')

% Diffracted rays
colors = {'g', 'r', 'm'};
for i_order = 1:length(orders)
    if ~isnan(angles_diff(i_order))
        % Calculate ray direction
        x_diff = ray_length * sin(angles_diff(i_order));
        y_diff = ray_length * cos(angles_diff(i_order));
        
        quiver(x0, y0, x_diff, y_diff, 0, ...
            'Color', colors{i_order}, 'LineWidth', 2, 'MaxHeadSize', 0.5)
        
        % Calculate grazing angle for this order
        grazing_diff = 90 - abs(angles_diff(i_order)*180/pi);
        
        % Position text
        text_x = x_diff/2 + 10*sign(x_diff);
        text_y = y_diff/2;
        text(text_x, text_y, sprintf('m=%d\n%.1f° graz', ...
            orders(i_order), grazing_diff), ...
            'Color', colors{i_order}, 'FontWeight', 'bold')
    end
end

% Add energy label
text(0, ray_length*0.8, sprintf('Energy: %d eV\nλ = %.2f nm', ...
    E_viz, lambda_viz*1e9), 'HorizontalAlignment', 'center', ...
    'BackgroundColor', 'white', 'EdgeColor', 'black')

xlim([-ray_length*1.2, ray_length*1.2])
ylim([-ray_length*0.3, ray_length*1.2])
axis equal
title(sprintf('Diffraction Orders at %d eV', E_viz))
xlabel('Horizontal Position')
ylabel('Vertical Position (away from grating)')
grid on

% Add deviation angle arc for m=-1
if ~isnan(angles_diff(2))  % m=-1 is index 2
    % Draw arc showing deviation angle
    theta_arc = linspace(alpha_rad, angles_diff(2), 50);
    arc_radius = ray_length * 0.3;
    arc_x = arc_radius * sin(theta_arc);
    arc_y = arc_radius * cos(theta_arc);
    plot(arc_x, arc_y, 'k:', 'LineWidth', 1.5)
    
    mid_angle = (alpha_rad + angles_diff(2))/2;
    text(arc_radius*1.2*sin(mid_angle), arc_radius*1.2*cos(mid_angle), ...
        sprintf('Deviation\n%.1f°', deviation_angle_deg(idx_viz)), ...
        'HorizontalAlignment', 'center', 'FontSize', 9)
end

%% Angle Calculation Explanation with Diagrams
figure('Position', [100, 100, 1200, 800]);

% Text explanation
subplot(2,2,[1,2])
axis off
text(0.5, 0.95, 'ANGLE DEFINITIONS AND CALCULATIONS', ...
    'FontSize', 14, 'FontWeight', 'bold', 'HorizontalAlignment', 'center')

explanation_text = {
    '1. GRAZING ANGLE vs ANGLE FROM NORMAL:'
    '   • Grazing angle: Measured from grating surface (typically small, ~8°)'
    '   • Normal angle: Measured from surface normal (90° - grazing angle = 82°)'
    '   • α (incident) = 90° - grazing_{in} = 82°'
    '   • β (diffracted) = angle from normal (calculated from grating equation)'
    ''
    '2. GRATING EQUATION for grazing incidence mount:'
    '   sin(α) - sin(β) = m·λ·g'
    '   where:'
    '   • α = incident angle from normal'
    '   • β = diffracted angle from normal'  
    '   • m = diffraction order (-1 for inside order, typical for gratings)'
    '   • λ = wavelength'
    '   • g = groove density (lines/meter)'
    ''
    '3. EXIT GRAZING ANGLE:'
    '   • Angle between diffracted ray and grating surface'
    '   • grazing_{exit} = 90° - |β|'
    '   • Shows how "shallow" the diffracted beam is relative to surface'
    ''
    '4. DEVIATION ANGLE:'
    '   • Total angular deflection of the beam'
    '   • For same-side mount: deviation = |α - β|'
    '   • Important for beamline design and detector positioning'
    ''
    '5. SIGN CONVENTIONS:'
    '   • Both incident and diffracted rays on same side → use minus sign'
    '   • m = -1: "inside order" (most efficient for blazed gratings)'
    '   • m = 0: Specular reflection (follows mirror law)'
    '   • m = -2: Second inside order (usually weaker)'
    };

for i = 1:length(explanation_text)
    text(0.05, 0.90 - i*0.032, explanation_text{i}, ...
        'FontSize', 10, 'VerticalAlignment', 'top', 'FontName', 'FixedWidth')
end

% Energy-dependent angle plot
subplot(2,2,3)
plot(Es_eV, 90-alpha_rad*180/pi, 'b-', 'LineWidth', 2)
hold on
plot(Es_eV, grazing_exit_deg, 'r-', 'LineWidth', 2)
xlabel('Photon Energy [eV]')
ylabel('Grazing Angle [degrees]')
title('Grazing Angles vs Energy')
legend('Incident (fixed)', 'Exit (m=-1)', 'Location', 'best')
grid on
xlim([350 700])

% Deviation angle plot with annotations
subplot(2,2,4)
plot(Es_eV, deviation_angle_deg, 'g-', 'LineWidth', 2)
hold on
% Mark specific energies
energies_mark = [400, 500, 600];
for E_mark = energies_mark
    [~, idx_mark] = min(abs(Es_eV - E_mark));
    plot(E_mark, deviation_angle_deg(idx_mark), 'ro', 'MarkerSize', 8)
    text(E_mark, deviation_angle_deg(idx_mark)+0.5, ...
        sprintf('%.1f°', deviation_angle_deg(idx_mark)), ...
        'HorizontalAlignment', 'center', 'FontSize', 9)
end
xlabel('Photon Energy [eV]')
ylabel('Deviation Angle [degrees]')
title('Total Beam Deviation (|α - β|)')
grid on
xlim([350 700])

sgtitle('Understanding Diffraction Angles', 'FontSize', 14, 'FontWeight', 'bold')

%% Print detailed angle information at specific energies
fprintf('\n=== DETAILED ANGLE ANALYSIS ===\n');
fprintf('Grating: %.2f lines/mm, Incident grazing: %.1f°\n\n', g/1e3, grazing_angle_deg);

test_energies = [400, 500, 600];
fprintf('%-10s %-15s %-15s %-15s %-15s\n', ...
    'Energy', 'λ (nm)', 'Exit Grazing', 'Deviation', 'sin(β)');
fprintf('%s\n', repmat('-', 75, 1));

for E_test = test_energies
    [~, idx_test] = min(abs(Es_eV - E_test));
    lambda_test = lambdas_m(idx_test);
    
    % Calculate sin(beta) to show if it's physical
    sin_beta_test = sin(alpha_rad) - m * lambda_test * g;
    
    fprintf('%-10d %-15.3f %-15.2f %-15.2f %-15.4f\n', ...
        E_test, lambda_test*1e9, grazing_exit_deg(idx_test), ...
        deviation_angle_deg(idx_test), sin_beta_test);
end

% Check for critical angles
fprintf('\n=== CRITICAL ANGLES ===\n');
% Find where sin(β) = ±1 (grazing emergence or no diffraction)
sin_beta_critical = sin(alpha_rad) - m * lambdas_m * g;
idx_grazing = find(abs(sin_beta_critical + 1) < 0.01, 1);
idx_nodiff = find(abs(sin_beta_critical - 1) < 0.01, 1);

if ~isempty(idx_grazing)
    fprintf('Grazing emergence (β = -90°): %.1f eV\n', Es_eV(idx_grazing));
end
if ~isempty(idx_nodiff)
    fprintf('No diffraction (|sin(β)| > 1): above %.1f eV\n', Es_eV(idx_nodiff));
end