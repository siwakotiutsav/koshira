import 'nepali_calendar_service.dart';

enum NepaliHolidayCategory {
  nationalHoliday,
  regionalHoliday,
  religiousFestival,
  culturalObservance,
  communityCelebration,
}

extension NepaliHolidayCategoryX on NepaliHolidayCategory {
  String get label => switch (this) {
        NepaliHolidayCategory.nationalHoliday => 'National Public Holiday',
        NepaliHolidayCategory.regionalHoliday => 'Regional Holiday',
        NepaliHolidayCategory.religiousFestival => 'Religious Festival',
        NepaliHolidayCategory.culturalObservance => 'Cultural Observance',
        NepaliHolidayCategory.communityCelebration => 'Community Celebration',
      };
}

class NepaliFestival {
  final String id;
  final String name;
  final String nepaliName;
  final DateTime adDate;
  final int bsYear;
  final int bsMonth;
  final int bsDay;
  final NepaliHolidayCategory category;
  final String region;
  final String community;
  final String description;
  final String source;
  final int sourceYear;
  final bool verified;

  const NepaliFestival({
    required this.id,
    required this.name,
    required this.nepaliName,
    required this.adDate,
    required this.bsYear,
    required this.bsMonth,
    required this.bsDay,
    required this.category,
    required this.region,
    required this.community,
    required this.description,
    required this.source,
    required this.sourceYear,
    this.verified = true,
  });

  String formattedBsDate({bool useNepaliNumerals = false}) {
    final m = NepaliCalendarService.nepaliMonthNames[bsMonth - 1];
    final d = NepaliCalendarService.formatNumber(
      bsDay,
      useNepaliNumerals: useNepaliNumerals,
    );
    final y = NepaliCalendarService.formatNumber(
      bsYear,
      useNepaliNumerals: useNepaliNumerals,
    );
    return '$d $m $y BS';
  }
}

/// Source-verified offline Nepali festival and public holiday registry.
///
/// Primary source for 2083 BS (April 14, 2026 – April 13, 2027 AD):
/// Government of Nepal, Ministry of Home Affairs — *Nepal Rajpatra*
/// (Vol. 75, No. 67) & Nepal Panchanga Nirnayak Vikas Samiti.
///
/// Future lunar dates without official Gazette publication are NEVER fabricated.
class NepaliFestivalsDatabase {
  static const String gazette2083Source =
      'Nepal Rajpatra Vol. 75, No. 67 (Ministry of Home Affairs, 2083 BS)';

  static final List<NepaliFestival> verified2083Festivals = [
    NepaliFestival(
      id: 'np_2083_new_year',
      name: 'Nepali New Year 2083',
      nepaliName: 'नयाँ वर्ष २०८३',
      adDate: DateTime(2026, 4, 14),
      bsYear: 2083,
      bsMonth: 1,
      bsDay: 1,
      category: NepaliHolidayCategory.nationalHoliday,
      region: 'Nationwide (Nepal)',
      community: 'All communities across Nepal',
      description:
          'First day of the Bikram Sambat solar calendar year 2083, celebrated nationwide with family gatherings and cultural festivities including Bisket Jatra in Bhaktapur.',
      source: gazette2083Source,
      sourceYear: 2083,
    ),
    NepaliFestival(
      id: 'np_2083_buddha_jayanti_ubhauli',
      name: 'Buddha Jayanti & Ubhauli Parva',
      nepaliName: 'बुद्ध जयन्ती तथा उभौली पर्व',
      adDate: DateTime(2026, 5, 1),
      bsYear: 2083,
      bsMonth: 1,
      bsDay: 18,
      category: NepaliHolidayCategory.nationalHoliday,
      region: 'Nationwide (Nepal)',
      community: 'Buddhist & Kirat (Rai, Limbu, Sunuwar, Yakkha) communities',
      description:
          'Commemorates the birth, enlightenment, and Mahaparinirvana of Siddhartha Gautama Buddha, and coincides with Kirat Ubhauli Parva celebrating the spring planting season.',
      source: gazette2083Source,
      sourceYear: 2083,
    ),
    NepaliFestival(
      id: 'np_2083_janai_purnima',
      name: 'Janai Purnima (Raksha Bandhan)',
      nepaliName: 'जनै पूर्णिमा / रक्षा बन्धन',
      adDate: DateTime(2026, 8, 28),
      bsYear: 2083,
      bsMonth: 5,
      bsDay: 12,
      category: NepaliHolidayCategory.nationalHoliday,
      region: 'Nationwide (Nepal)',
      community: 'Hindu & Newar (Kwati Punhi) communities',
      description:
          'Full-moon observance of sacred thread renewal and protective wrist threads (Raksha Bandhan), celebrated with traditional nine-bean soup (kwati) and pilgrimages such as Gosaikunda.',
      source: gazette2083Source,
      sourceYear: 2083,
    ),
    NepaliFestival(
      id: 'np_2083_gai_jatra',
      name: 'Gai Jatra',
      nepaliName: 'गाईजात्रा',
      adDate: DateTime(2026, 8, 29),
      bsYear: 2083,
      bsMonth: 5,
      bsDay: 13,
      category: NepaliHolidayCategory.regionalHoliday,
      region: 'Kathmandu Valley & designated Newar heritage areas',
      community: 'Newar community',
      description:
          'Historic festival of remembrance honoring loved ones who passed away during the preceding year through processions, music, and traditional community satire.',
      source: gazette2083Source,
      sourceYear: 2083,
    ),
    NepaliFestival(
      id: 'np_2083_teej',
      name: 'Haritalika Teej',
      nepaliName: 'हरितालिका तीज',
      adDate: DateTime(2026, 9, 14),
      bsYear: 2083,
      bsMonth: 5,
      bsDay: 29,
      category: NepaliHolidayCategory.religiousFestival,
      region: 'Nationwide (public holiday for women employees)',
      community: 'Nepali women across Hindu communities',
      description:
          'Festival of devotion, songs, folk dances, and family reunions observed on Bhadra Shukla Tritiya.',
      source: gazette2083Source,
      sourceYear: 2083,
    ),
    NepaliFestival(
      id: 'np_2083_constitution_day',
      name: 'Constitution Day',
      nepaliName: 'संविधान दिवस',
      adDate: DateTime(2026, 9, 19),
      bsYear: 2083,
      bsMonth: 6,
      bsDay: 3,
      category: NepaliHolidayCategory.nationalHoliday,
      region: 'Nationwide (Nepal)',
      community: 'National civic observance',
      description:
          'Commemorates the promulgation of the Constitution of Nepal on 3 Asoj 2072 BS.',
      source: gazette2083Source,
      sourceYear: 2083,
    ),
    NepaliFestival(
      id: 'np_2083_indra_jatra',
      name: 'Indra Jatra (Yenya Punhi)',
      nepaliName: 'इन्द्रजात्रा (येँयाः पुन्ही)',
      adDate: DateTime(2026, 9, 25),
      bsYear: 2083,
      bsMonth: 6,
      bsDay: 9,
      category: NepaliHolidayCategory.regionalHoliday,
      region: 'Kathmandu Valley',
      community: 'Newar community & Kathmandu Valley residents',
      description:
          'Major street festival in Kathmandu featuring the raising of the ceremonial Yosin pole, traditional masked dances (Lakhey, Pulukisi), and the chariot procession of Kumari, Ganesh, and Bhairav.',
      source: gazette2083Source,
      sourceYear: 2083,
    ),
    NepaliFestival(
      id: 'np_2083_ghatasthapana',
      name: 'Ghatasthapana (Dashain Begins)',
      nepaliName: 'घटस्थापना',
      adDate: DateTime(2026, 10, 11),
      bsYear: 2083,
      bsMonth: 6,
      bsDay: 25,
      category: NepaliHolidayCategory.nationalHoliday,
      region: 'Nationwide (Nepal)',
      community: 'Observed across Nepal',
      description:
          'Marks the first day of Bada Dashain when sacred barley seeds (jamara) are sown in households and temples.',
      source: gazette2083Source,
      sourceYear: 2083,
    ),
    NepaliFestival(
      id: 'np_2083_fulpati',
      name: 'Fulpati (Dashain)',
      nepaliName: 'फूलपाती',
      adDate: DateTime(2026, 10, 17),
      bsYear: 2083,
      bsMonth: 6,
      bsDay: 31,
      category: NepaliHolidayCategory.nationalHoliday,
      region: 'Nationwide (Nepal)',
      community: 'Observed across Nepal',
      description:
          'Seventh day of Dashain celebrating the ceremonial arrival of sacred flowers and foliage (Fulpati) and the start of the main Dashain holiday period.',
      source: gazette2083Source,
      sourceYear: 2083,
    ),
    NepaliFestival(
      id: 'np_2083_maha_ashtami',
      name: 'Maha Ashtami (Dashain)',
      nepaliName: 'महाअष्टमी',
      adDate: DateTime(2026, 10, 18),
      bsYear: 2083,
      bsMonth: 7,
      bsDay: 1,
      category: NepaliHolidayCategory.nationalHoliday,
      region: 'Nationwide (Nepal)',
      community: 'Observed across Nepal',
      description:
          'Eighth day of Dashain featuring special worship of Goddess Durga and Kalaratri rituals.',
      source: gazette2083Source,
      sourceYear: 2083,
    ),
    NepaliFestival(
      id: 'np_2083_maha_navami',
      name: 'Maha Navami (Dashain)',
      nepaliName: 'महानवमी',
      adDate: DateTime(2026, 10, 20),
      bsYear: 2083,
      bsMonth: 7,
      bsDay: 3,
      category: NepaliHolidayCategory.nationalHoliday,
      region: 'Nationwide (Nepal)',
      community: 'Observed across Nepal',
      description:
          'Ninth day of Dashain when the historic Taleju Temple in Kathmandu Durbar Square opens to the public and tools/vehicles are blessed.',
      source: gazette2083Source,
      sourceYear: 2083,
    ),
    NepaliFestival(
      id: 'np_2083_vijaya_dashami',
      name: 'Vijaya Dashami (Dashain)',
      nepaliName: 'विजयादशमी (दशैं)',
      adDate: DateTime(2026, 10, 21),
      bsYear: 2083,
      bsMonth: 7,
      bsDay: 4,
      category: NepaliHolidayCategory.nationalHoliday,
      region: 'Nationwide (Nepal)',
      community: 'Observed nationwide',
      description:
          'Main day of Nepal\'s largest festival, when families gather to receive tika and jamara blessings from elders.',
      source: gazette2083Source,
      sourceYear: 2083,
    ),
    NepaliFestival(
      id: 'np_2083_laxmi_puja',
      name: 'Laxmi Puja (Tihar)',
      nepaliName: 'लक्ष्मीपूजा (तिहार)',
      adDate: DateTime(2026, 11, 8),
      bsYear: 2083,
      bsMonth: 7,
      bsDay: 22,
      category: NepaliHolidayCategory.nationalHoliday,
      region: 'Nationwide (Nepal)',
      community: 'Observed nationwide',
      description:
          'Festival of lights during Tihar honoring Goddess Laxmi with oil lamps, marigold garlands, rangoli patterns, and traditional Bhailo songs.',
      source: gazette2083Source,
      sourceYear: 2083,
    ),
    NepaliFestival(
      id: 'np_2083_nepal_sambat_mha_puja',
      name: 'Nepal Sambat 1147 New Year & Mha Puja',
      nepaliName: 'नेपाल संवत् ११४७ / म्हपूजा',
      adDate: DateTime(2026, 11, 10),
      bsYear: 2083,
      bsMonth: 7,
      bsDay: 24,
      category: NepaliHolidayCategory.nationalHoliday,
      region: 'Nationwide (Nepal)',
      community: 'Newar community & nationwide observance',
      description:
          'Marks the start of Nepal Sambat 1147 (Nepal\'s indigenous lunar era) and Mha Puja, a ritual honoring the self and inner spirit, alongside Govardhan Puja.',
      source: gazette2083Source,
      sourceYear: 2083,
    ),
    NepaliFestival(
      id: 'np_2083_bhai_tika',
      name: 'Bhai Tika (Tihar)',
      nepaliName: 'भाइटीका (तिहार)',
      adDate: DateTime(2026, 11, 11),
      bsYear: 2083,
      bsMonth: 7,
      bsDay: 25,
      category: NepaliHolidayCategory.nationalHoliday,
      region: 'Nationwide (Nepal)',
      community: 'Observed nationwide',
      description:
          'Concluding day of Tihar celebrating the bond between sisters and brothers with seven-colored tika, garlands, and gifts.',
      source: gazette2083Source,
      sourceYear: 2083,
    ),
    NepaliFestival(
      id: 'np_2083_chhath',
      name: 'Chhath Parva',
      nepaliName: 'छठ पर्व',
      adDate: DateTime(2026, 11, 15),
      bsYear: 2083,
      bsMonth: 7,
      bsDay: 29,
      category: NepaliHolidayCategory.nationalHoliday,
      region: 'Nationwide (especially Madhesh / Terai & Kathmandu)',
      community: 'Maithil, Bhojpuri, Tharu & wider Nepali communities',
      description:
          'Ancient solar festival offering evening (Sandhya Arghya) and dawn prayers along riverbanks and ponds in gratitude to the Sun God (Surya) and Chhathi Maiya.',
      source: gazette2083Source,
      sourceYear: 2083,
    ),
    NepaliFestival(
      id: 'np_2083_udhauli_yomari',
      name: 'Udhauli Parva & Yomari Punhi',
      nepaliName: 'उधौली पर्व / योमरी पुन्ही',
      adDate: DateTime(2026, 12, 24),
      bsYear: 2083,
      bsMonth: 9,
      bsDay: 9,
      category: NepaliHolidayCategory.nationalHoliday,
      region: 'Nationwide (Nepal)',
      community: 'Kirat (Rai, Limbu, Sunuwar, Yakkha) & Newar communities',
      description:
          'Harvest thanksgiving celebrating Kirat Udhauli with traditional Sakela dances alongside Newar Yomari Punhi, sharing steamed rice-flour yomari dumplings.',
      source: gazette2083Source,
      sourceYear: 2083,
    ),
    NepaliFestival(
      id: 'np_2083_tamu_lhosar',
      name: 'Tamu Lhosar',
      nepaliName: 'तमु ल्होसार',
      adDate: DateTime(2026, 12, 30),
      bsYear: 2083,
      bsMonth: 9,
      bsDay: 15,
      category: NepaliHolidayCategory.nationalHoliday,
      region: 'Nationwide (Nepal)',
      community: 'Gurung (Tamu) community',
      description:
          'Traditional New Year of the Gurung (Tamu) community, celebrated on 15 Poush with cultural gatherings, traditional attire, and blessings for the coming year.',
      source: gazette2083Source,
      sourceYear: 2083,
    ),
    NepaliFestival(
      id: 'np_2083_maghe_sankranti',
      name: 'Maghe Sankranti / Maghi Parva',
      nepaliName: 'माघे संक्रान्ति / माघी पर्व',
      adDate: DateTime(2027, 1, 15),
      bsYear: 2083,
      bsMonth: 10,
      bsDay: 1,
      category: NepaliHolidayCategory.nationalHoliday,
      region: 'Nationwide (Nepal)',
      community: 'Tharu (Maghi New Year), Magar & communities across Nepal',
      description:
          'First day of Magh marking the winter solstice transition; celebrated as the New Year (Maghi) by the Tharu community, a major festival of the Magar community, and nationwide with sesame sweets, yam, and ghee.',
      source: gazette2083Source,
      sourceYear: 2083,
    ),
    NepaliFestival(
      id: 'np_2083_sonam_lhosar',
      name: 'Sonam Lhosar',
      nepaliName: 'सोनाम ल्होसार',
      adDate: DateTime(2027, 2, 7),
      bsYear: 2083,
      bsMonth: 10,
      bsDay: 24,
      category: NepaliHolidayCategory.nationalHoliday,
      region: 'Nationwide (Nepal)',
      community: 'Tamang & Hyolmo communities',
      description:
          'Traditional New Year of the Tamang community celebrated with Damphu music, Tamang Selo songs, family feasts, and prayers for harmony.',
      source: gazette2083Source,
      sourceYear: 2083,
    ),
    NepaliFestival(
      id: 'np_2083_democracy_day',
      name: 'National Democracy Day',
      nepaliName: 'राष्ट्रिय प्रजातन्त्र दिवस',
      adDate: DateTime(2027, 2, 19),
      bsYear: 2083,
      bsMonth: 11,
      bsDay: 7,
      category: NepaliHolidayCategory.nationalHoliday,
      region: 'Nationwide (Nepal)',
      community: 'National civic observance',
      description:
          'Commemorates the historic introduction of democracy in Nepal on 7 Falgun 2007 BS.',
      source: gazette2083Source,
      sourceYear: 2083,
    ),
    NepaliFestival(
      id: 'np_2083_maha_shivaratri',
      name: 'Maha Shivaratri',
      nepaliName: 'महाशिवरात्रि',
      adDate: DateTime(2027, 3, 6),
      bsYear: 2083,
      bsMonth: 11,
      bsDay: 22,
      category: NepaliHolidayCategory.nationalHoliday,
      region: 'Nationwide (Nepal)',
      community: 'Hindu devotees nationwide',
      description:
          'Sacred night dedicated to Lord Shiva with major gatherings at Pashupatinath Temple and shrines across Nepal.',
      source: gazette2083Source,
      sourceYear: 2083,
    ),
    NepaliFestival(
      id: 'np_2083_gyalpo_lhosar',
      name: 'Gyalpo Lhosar',
      nepaliName: 'ग्याल्पो ल्होसार',
      adDate: DateTime(2027, 3, 9),
      bsYear: 2083,
      bsMonth: 11,
      bsDay: 25,
      category: NepaliHolidayCategory.nationalHoliday,
      region: 'Nationwide (Nepal)',
      community: 'Sherpa, Bhote, Walung & Himalayan communities',
      description:
          'Traditional New Year of the Sherpa and Himalayan Buddhist communities celebrated with monastery prayers, khapse pastries, and traditional dances.',
      source: gazette2083Source,
      sourceYear: 2083,
    ),
    NepaliFestival(
      id: 'np_2083_holi_hills',
      name: 'Fagu Purnima (Holi — Hill & Mountain Districts)',
      nepaliName: 'फागु पूर्णिमा (पहाडी जिल्ला)',
      adDate: DateTime(2027, 3, 21),
      bsYear: 2083,
      bsMonth: 12,
      bsDay: 7,
      category: NepaliHolidayCategory.regionalHoliday,
      region: 'Hill & Mountain Districts of Nepal',
      community: 'Observed across hill and mountain districts',
      description:
          'Spring festival of colors celebrated on Falgun Shukla Purnima across Kathmandu Valley and Nepal\'s hill and mountain districts.',
      source: gazette2083Source,
      sourceYear: 2083,
    ),
    NepaliFestival(
      id: 'np_2083_holi_terai',
      name: 'Fagu Purnima (Holi — Terai Districts)',
      nepaliName: 'फागु पूर्णिमा (तराई जिल्ला)',
      adDate: DateTime(2027, 3, 22),
      bsYear: 2083,
      bsMonth: 12,
      bsDay: 8,
      category: NepaliHolidayCategory.regionalHoliday,
      region: 'Terai / Madhesh Districts of Nepal',
      community: 'Observed across Terai districts',
      description:
          'Spring festival of colors celebrated on the day following the full moon across Nepal\'s Terai districts.',
      source: gazette2083Source,
      sourceYear: 2083,
    ),
  ];

  static bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  /// Returns all verified festivals matching Gregorian [adDate].
  /// For fixed solar civic observances in future years beyond 2083 BS (e.g.
  /// 1 Baisakh New Year, 3 Asoj Constitution Day, 1 Magh Maghe Sankranti,
  /// 7 Falgun Democracy Day), marks them explicitly as `verified: false`
  /// pending that year's Nepal Rajpatra publication. Lunar festivals are never
  /// fabricated for unannounced years.
  static List<NepaliFestival> festivalsForAdDate(DateTime adDate) {
    final exact = verified2083Festivals
        .where((f) => _sameDay(f.adDate, adDate))
        .toList();
    if (exact.isNotEmpty) return exact;

    final bs = NepaliCalendarService.tryAdToBs(adDate).value;
    if (bs == null || bs.year == 2083) return const [];

    // Fixed solar BS dates in other supported years (transparently marked unconfirmed)
    final solar = _unconfirmedSolarObservanceFor(bs, adDate);
    return solar != null ? [solar] : const [];
  }

  static NepaliFestival? _unconfirmedSolarObservanceFor(
    BsDate bs,
    DateTime adDate,
  ) {
    final cleanAd = DateTime(adDate.year, adDate.month, adDate.day);
    const pendingSource =
        'Fixed BS solar observance (unconfirmed — pending official Nepal Rajpatra notice)';
    if (bs.month == 1 && bs.day == 1) {
      return NepaliFestival(
        id: 'np_${bs.year}_new_year',
        name: 'Nepali New Year ${bs.year}',
        nepaliName:
            'नयाँ वर्ष ${NepaliCalendarService.toNepaliDigits('${bs.year}')}',
        adDate: cleanAd,
        bsYear: bs.year,
        bsMonth: 1,
        bsDay: 1,
        category: NepaliHolidayCategory.culturalObservance,
        region: 'Nationwide (Nepal)',
        community: 'All communities across Nepal',
        description: 'First day of Bikram Sambat year ${bs.year}.',
        source: pendingSource,
        sourceYear: bs.year,
        verified: false,
      );
    }
    if (bs.month == 6 && bs.day == 3) {
      return NepaliFestival(
        id: 'np_${bs.year}_constitution_day',
        name: 'Constitution Day',
        nepaliName: 'संविधान दिवस',
        adDate: cleanAd,
        bsYear: bs.year,
        bsMonth: 6,
        bsDay: 3,
        category: NepaliHolidayCategory.culturalObservance,
        region: 'Nationwide (Nepal)',
        community: 'National civic observance',
        description: 'Annual commemoration of the Constitution of Nepal (3 Asoj).',
        source: pendingSource,
        sourceYear: bs.year,
        verified: false,
      );
    }
    if (bs.month == 10 && bs.day == 1) {
      return NepaliFestival(
        id: 'np_${bs.year}_maghe_sankranti',
        name: 'Maghe Sankranti / Maghi Parva',
        nepaliName: 'माघे संक्रान्ति / माघी पर्व',
        adDate: cleanAd,
        bsYear: bs.year,
        bsMonth: 10,
        bsDay: 1,
        category: NepaliHolidayCategory.culturalObservance,
        region: 'Nationwide (Nepal)',
        community: 'Tharu, Magar & communities across Nepal',
        description: 'First day of Magh solar transition and Tharu Maghi New Year.',
        source: pendingSource,
        sourceYear: bs.year,
        verified: false,
      );
    }
    if (bs.month == 11 && bs.day == 7) {
      return NepaliFestival(
        id: 'np_${bs.year}_democracy_day',
        name: 'National Democracy Day',
        nepaliName: 'राष्ट्रिय प्रजातन्त्र दिवस',
        adDate: cleanAd,
        bsYear: bs.year,
        bsMonth: 11,
        bsDay: 7,
        category: NepaliHolidayCategory.culturalObservance,
        region: 'Nationwide (Nepal)',
        community: 'National civic observance',
        description: 'Annual commemoration of Nepal\'s Democracy Day (7 Falgun).',
        source: pendingSource,
        sourceYear: bs.year,
        verified: false,
      );
    }
    return null;
  }

  static NepaliFestival? festivalById(String id) {
    for (final f in verified2083Festivals) {
      if (f.id == id) return f;
    }
    return null;
  }

  static List<NepaliFestival> upcomingVerifiedFestivals({
    DateTime? from,
    int limit = 25,
  }) {
    final base = from ?? DateTime.now();
    final startOfToday = DateTime(base.year, base.month, base.day);
    return verified2083Festivals
        .where((f) => !f.adDate.isBefore(startOfToday))
        .take(limit)
        .toList();
  }
}
