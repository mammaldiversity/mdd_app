import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mdd/screens/country/country_distribution_text.dart';
import 'package:mdd/screens/taxon/mil_images.dart';
import 'package:mdd/screens/taxon/distribution_map.dart';
import 'package:mdd/screens/taxon/external_resources.dart';
import 'package:mdd/screens/shared/loadings.dart';
import 'package:mdd/screens/taxon/common.dart';
import 'package:mdd/screens/taxon/correction.dart';
import 'package:mdd/screens/taxon/synonyms.dart';
import 'package:mdd/screens/taxon/taxonomy.dart';
import 'package:mdd/services/database/database.dart';
import 'package:mdd/services/providers/species.dart';
import 'package:mdd/services/species_list.dart';
import 'package:mdd/screens/shared/home_button.dart';

class SpeciesPage extends ConsumerStatefulWidget {
  const SpeciesPage({super.key, this.mddId});

  /// The species to show. When null, the page shows the current global
  /// species ID.
  final int? mddId;

  @override
  ConsumerState<SpeciesPage> createState() => _SpeciesPageState();
}

class _SpeciesPageState extends ConsumerState<SpeciesPage> {
  /// The species this page was opened for. Opening another species from
  /// here (e.g. through a higher taxon page) changes the global ID, so the
  /// page keeps its own copy and scopes its providers to it.
  late final int _mddID = widget.mddId ?? ref.read(currentMddIDProvider);

  @override
  Widget build(BuildContext context) {
    return ProviderScope(
      overrides: [
        currentMddIDProvider.overrideWith(() => CurrentMddID(_mddID)),
      ],
      child: const _SpeciesView(),
    );
  }
}

class _SpeciesView extends ConsumerWidget {
  const _SpeciesView();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Taxon Information'),
        actions: const [HomeButton()],
      ),
      body: SafeArea(
        child: Center(
          child: ref
              .watch(taxonDataProvider)
              .when(
                data: (TaxonomyData taxonData) {
                  return TaxonForm(taxonData: taxonData);
                },
                loading: () => const SimpleLoadingOnly(),
                error: (Object error, StackTrace stackTrace) {
                  return Text('Error: $error');
                },
              ),
        ),
      ),
    );
  }
}

class TaxonForm extends StatelessWidget {
  const TaxonForm({super.key, required this.taxonData});

  final TaxonomyData taxonData;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1600),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: <Widget>[
              SelectionArea(child: SpeciesDetails(taxonData: taxonData)),
              Expanded(
                child: SingleChildScrollView(
                  child: SelectionArea(
                    child: Column(
                      children: [
                        OtherDetailsResponsive(taxonData: taxonData),
                        const SizedBox(height: 16),
                        const CorrectionRequest(),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class SpeciesDetails extends StatelessWidget {
  const SpeciesDetails({super.key, required this.taxonData});

  final TaxonomyData taxonData;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(0, 4, 0, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: <Widget>[
          SpeciesTextView(taxonData: taxonData),
          const SizedBox(height: 4),
          Text(
            taxonData.mainCommonName ?? '',
            style: Theme.of(context).textTheme.titleMedium?.apply(
              color: Theme.of(context).colorScheme.primary,
            ),
            textAlign: TextAlign.left,
          ),
          const SizedBox(height: 4),
          const Divider(),
        ],
      ),
    );
  }
}

class OtherDetailsResponsive extends StatelessWidget {
  const OtherDetailsResponsive({super.key, required this.taxonData});

  final TaxonomyData taxonData;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth > 800) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const MilImagesWidget(),
                    ClassificationContainer(taxonData: taxonData),
                    const SizedBox(height: 8),
                    SpeciesInfoList(taxonData: taxonData),
                  ],
                ),
              ),
              const SizedBox(width: 24),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    DistributionMap(
                      countryDistribution: taxonData.countryDistribution,
                    ),
                    const SynonymList(),
                    ExternalResourcesPanel(taxonData: taxonData),
                  ],
                ),
              ),
            ],
          );
        } else {
          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const MilImagesWidget(),
              ClassificationContainer(taxonData: taxonData),
              const SizedBox(height: 8),
              DistributionMap(
                countryDistribution: taxonData.countryDistribution,
              ),
              const SizedBox(height: 8),
              SpeciesInfoList(taxonData: taxonData),
              const SynonymList(),
              ExternalResourcesPanel(taxonData: taxonData),
            ],
          );
        }
      },
    );
  }
}

class SpeciesStatus extends StatelessWidget {
  const SpeciesStatus({super.key, required this.taxonData});

  final TaxonomyData taxonData;

  @override
  Widget build(BuildContext context) {
    final bool isLiving = taxonData.extinct == 0;
    final bool isExtinct = taxonData.extinct == 1;
    final bool isDomesticated = taxonData.domestic == 1;
    final bool isInTheWild = taxonData.domestic == 0;
    final bool isMSW3 = taxonData.diffSinceMSW3 == '0';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Species status', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            if (isLiving)
              _StatusChip(text: 'Living', color: Colors.teal.shade700),
            if (isExtinct)
              _StatusChip(text: 'Extinct', color: Colors.blueGrey.shade700),
            if (isDomesticated)
              // White on amber is 2:1, so this chip uses black text.
              _StatusChip(
                text: 'Domesticated',
                color: Colors.amber.shade700,
                textColor: Colors.black,
              ),
            if (isInTheWild)
              _StatusChip(
                text: 'Found in the wild',
                color: Colors.blue.shade700,
              ),
            if (isMSW3)
              _StatusChip(
                text: 'Listed in MSW3 2005',
                color: Colors.deepPurple.shade700,
              ),
          ],
        ),
      ],
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({
    required this.text,
    required this.color,
    this.textColor = Colors.white,
  });

  final String text;
  final Color color;
  final Color textColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: textColor,
          fontSize: 14,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class SpeciesInfoList extends StatelessWidget {
  const SpeciesInfoList({super.key, required this.taxonData});

  final TaxonomyData taxonData;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SpeciesStatus(taxonData: taxonData),
        ContentText(
          title: 'Authority citation',
          content: taxonData.authoritySpeciesCitation,
        ),
        ContentText(
          title: 'Authority publication link',
          content: taxonData.authoritySpeciesLink,
          isUrl: true,
        ),
        ContentText(
          title: 'Original name as described',
          content: taxonData.originalNameCombination?.replaceAll('_', ' '),
          isItalic: true,
        ),
        ContentText(
          title: 'Other common names',
          content: taxonData.otherCommonNames,
        ),
        ContentText(title: 'Type material', content: taxonData.typeVoucher),
        ContentText(title: 'Type kind', content: taxonData.typeKind),
        ContentText(
          title: 'Type specimen URI',
          content: taxonData.typeVoucherURIs,
          isUrl: true,
        ),
        ContentText(title: 'Type locality', content: taxonData.typeLocality),
        ContentText(
          title: 'Biogeographic realm',
          content: taxonData.biogeographicRealm,
        ),
        CountryDistributionText(distribution: taxonData.countryDistribution),
        ContentText(
          title: 'Subregion distribution',
          content: taxonData.subregionDistribution,
        ),
        ContentText(
          title: 'Distribution notes',
          content: taxonData.distributionNotes,
        ),
        ContentText(
          title: 'Distribution references',
          content: taxonData.distributionNotesCitation,
        ),
        if (taxonData.taxonomyNotes != 'NA')
          ContentText(
            title: 'Taxonomy notes',
            content: taxonData.taxonomyNotes,
          ),
        if (taxonData.taxonomyNotesCitation != 'NA')
          ContentText(
            title: 'Taxonomy notes citation',
            content: taxonData.taxonomyNotesCitation,
          ),
        ContentText(
          title: 'IUCN Red List status',
          content: matchIUCNStatus(taxonData.iucnStatus),
        ),
        ContentText(
          title: 'Species Permalink',
          content: generatePermanentLink(taxonData.id),
          isUrl: true,
        ),
        const SizedBox(height: 8),
      ],
    );
  }
}

class SpeciesTextView extends StatelessWidget {
  const SpeciesTextView({super.key, required this.taxonData});

  final TaxonomyData taxonData;

  @override
  Widget build(BuildContext context) {
    final SpeciesText speciesText = SpeciesText(taxonData: taxonData);
    return Text.rich(
      TextSpan(
        children: <TextSpan>[
          TextSpan(
            text: speciesText.speciesName,
            style: Theme.of(context).textTheme.titleLarge?.apply(
              fontFamily: 'Libre Baskerville',
              fontStyle: FontStyle.italic,
              fontWeightDelta: 1,
              fontSizeDelta: 4,
              letterSpacingDelta: 0.8,
            ),
          ),
          const TextSpan(text: '\n'),
          TextSpan(
            text: speciesText.speciesAuthorCitation,
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ],
      ),
      textAlign: TextAlign.center,
    );
  }
}
