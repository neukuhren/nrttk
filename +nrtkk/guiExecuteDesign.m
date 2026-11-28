function [candidates, designResult, modeStr] = guiExecuteDesign(sys, targets)
% guiExecuteDesign — ранжирование + экстраполяция (без figure, для GUI и тестов).

    sys.setTargets(targets);
    sys.performDesign();
    candidates = sys.getCandidates();
    if isempty(candidates)
        error('NRTKK:GuiDesign', 'Таблица кандидатов пуста.');
    end
    analogRow = candidates(1, :);
    designResult = sys.extrapolateNewMachine(analogRow, targets);
    modeStr = char(sys.extrapolationModeActive);
end