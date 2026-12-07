package com.example.demo.repository;

import com.example.demo.entity.CourtAddon;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.Collection;
import java.util.List;

public interface CourtAddonRepository extends JpaRepository<CourtAddon, Long> {
    List<CourtAddon> findByClubIdAndActiveTrueOrderByCategoryAscNameAsc(Long clubId);

    List<CourtAddon> findByClubIdAndActiveTrueAndIdIn(Long clubId, Collection<Long> ids);
}
