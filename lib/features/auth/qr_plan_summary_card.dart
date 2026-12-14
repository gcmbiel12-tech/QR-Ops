import 'package:flutter/material.dart';

import '../../domain/qr_ops_plan.dart';

class QrPlanSummaryCard extends StatelessWidget {
  const QrPlanSummaryCard({super.key, this.capabilities = QrOpsPlans.free});

  final QrOpsPlanCapabilities capabilities;

  @override
  Widget build(BuildContext context) {
    final plan = capabilities;
    final isProfessional = identical(plan, QrOpsPlans.professional);
    final textTheme = Theme.of(context).textTheme;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.workspace_premium_outlined,
                  color: Theme.of(context).colorScheme.primary,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Plano atual', style: textTheme.titleSmall),
                      Text(
                        isProfessional ? 'Premium' : 'Gratuito',
                        style: textTheme.titleLarge,
                      ),
                    ],
                  ),
                ),
                const Chip(
                  label: Text('Ativo'),
                  visualDensity: VisualDensity.compact,
                ),
              ],
            ),
            const SizedBox(height: 12),
            const Divider(height: 1),
            const SizedBox(height: 8),
            _PlanBenefit(
              icon: Icons.qr_code_2,
              text: 'Criação individual ilimitada',
            ),
            _PlanBenefit(
              icon: Icons.grid_view_outlined,
              text:
                  'Até ${plan.batchCreationLimit} QR Codes por operação em massa',
            ),
            const _PlanBenefit(
              icon: Icons.qr_code_scanner,
              text: 'Leitura de QR Codes e códigos de barras ilimitada',
            ),
            _PlanBenefit(
              icon: Icons.palette_outlined,
              text:
                  '${plan.visualModelIds.length} modelos, ${plan.visualPaletteIds.length} paletas e ${plan.visualFrames.length} molduras',
            ),
            _PlanBenefit(
              icon: Icons.image_outlined,
              text:
                  'PNG até ${plan.pngResolutions.last} × ${plan.pngResolutions.last} px',
            ),
            _PlanBenefit(
              icon: Icons.lock_outline,
              text: isProfessional
                  ? 'Logo e cores personalizadas disponíveis'
                  : 'Logo e cores personalizadas disponíveis no Premium',
            ),
            const _PlanBenefit(
              icon: Icons.history,
              text: 'Leituras mantidas por 7 dias; QR Codes salvos não expiram',
            ),
            const SizedBox(height: 8),
            Text(
              isProfessional
                  ? 'Os recursos Premium estão ativos nesta conta.'
                  : 'O plano gratuito permanece disponível sem assinatura. '
                        'Os recursos Premium ainda não estão disponíveis para ativação.',
              style: textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}

class _PlanBenefit extends StatelessWidget {
  const _PlanBenefit({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18),
          const SizedBox(width: 10),
          Expanded(child: Text(text)),
        ],
      ),
    );
  }
}
