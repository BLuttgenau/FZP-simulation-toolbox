function validate_energy_conservation(efficiency_matrix, orders)
    % Check that total efficiency doesn't exceed 1
    fprintf('\n=== ENERGY CONSERVATION CHECK ===\n');
    
    total_eff = sum(efficiency_matrix, 2);
    
    fprintf('Total efficiency statistics:\n');
    fprintf('  Maximum: %.4f\n', max(total_eff));
    fprintf('  Minimum: %.4f\n', min(total_eff));
    fprintf('  Mean: %.4f\n', mean(total_eff));
    
    if any(total_eff > 1.0001)  % Allow small numerical error
        warning('Energy conservation violated! Total efficiency > 1');
        problematic = find(total_eff > 1.0001);
        for idx = problematic'
            fprintf('  Energy index %d: total = %.4f\n', idx, total_eff(idx));
        end
    else
        fprintf('Energy conservation satisfied (all total efficiencies ≤ 1)\n');
    end
    
    % Check for unexpected zeros
    if any(total_eff < 0.1)
        fprintf('\nWarning: Very low total efficiency detected:\n');
        low_eff = find(total_eff < 0.1);
        for idx = low_eff'
            fprintf('  Energy index %d: total = %.4f\n', idx, total_eff(idx));
        end
    end
end
