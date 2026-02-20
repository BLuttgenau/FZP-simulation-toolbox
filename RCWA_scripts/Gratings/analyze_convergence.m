function analyze_convergence(period, wavelength, textures, theta_inc, phi_inc)
    % Test convergence with different numbers of Fourier orders
    fprintf('\n=== CONVERGENCE ANALYSIS ===\n');
    fprintf('Testing convergence at %.1f nm wavelength\n', wavelength);
    
    test_orders = [11, 21, 31, 41, 51];
    eff_m1 = zeros(length(test_orders), 1);
    eff_0 = zeros(length(test_orders), 1);
    
    for i = 1:length(test_orders)
        nn = test_orders(i);
        
        % Run RETICOLO calculation
        aa = res1(wavelength*1e-9, period, textures, nn, theta_inc * pi/180);
        
        % Extract efficiencies from aa{2}{2} and orders from aa{2}{3}
        if iscell(aa) && length(aa) >= 2 && iscell(aa{2}) && length(aa{2}) >= 3
            m_orders = aa{2}{3}(1, :);  % Diffraction orders
            eff_data = aa{2}{2};         % Efficiency data
            
            % Convert to power if needed
            if sum(eff_data(1,:)) > 1.5
                effTE = abs(eff_data(1, :)).^2;
            else
                effTE = abs(eff_data(1, :));
            end
            
            % Normalize if needed
            if sum(effTE) > 1.01
                effTE = effTE / sum(effTE);
            end
            
            % Find m=-1 and m=0 orders
            m1_idx = find(abs(m_orders - (-1)) < 0.1);
            m0_idx = find(abs(m_orders - 0) < 0.1);
            
            if ~isempty(m1_idx)
                eff_m1(i) = effTE(m1_idx(1));
            end
            if ~isempty(m0_idx)
                eff_0(i) = effTE(m0_idx(1));
            end
        else
            fprintf('Warning: Unexpected output format for nn=%d\n', nn);
        end
        
        fprintf('  nn=%2d: m=-1 eff=%.6f, m=0 eff=%.6f\n', nn, eff_m1(i), eff_0(i));
    end
    
    % Check convergence
    if length(test_orders) > 1
        rel_change_m1 = abs(diff(eff_m1)) ./ eff_m1(1:end-1);
        rel_change_0 = abs(diff(eff_0)) ./ eff_0(1:end-1);
        
        fprintf('\nRelative changes:\n');
        for i = 1:length(test_orders)-1
            fprintf('  nn=%d to %d: m=-1: %.2e, m=0: %.2e\n', ...
                    test_orders(i), test_orders(i+1), ...
                    rel_change_m1(i), rel_change_0(i));
        end
        
        if rel_change_m1(end) < 0.01 && rel_change_0(end) < 0.01
            fprintf('Convergence achieved (relative change < 1%%)\n');
        else
            fprintf('Warning: May need more Fourier orders for full convergence\n');
        end
    end
end